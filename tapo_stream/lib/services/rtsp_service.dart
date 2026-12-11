import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recording_service.dart';

enum StreamStatus { idle, connecting, playing, buffering, reconnecting, error }

class StreamState {
  final StreamStatus status;
  final String? errorMessage;

  const StreamState({required this.status, this.errorMessage});

  const StreamState.idle() : this(status: StreamStatus.idle);
}

class RecordingState {
  final bool isRecording;
  final String? outputPath;
  final DateTime? startedAt;

  const RecordingState({
    required this.isRecording,
    this.outputPath,
    this.startedAt,
  });

  const RecordingState.idle() : this(isRecording: false);
}

/// Owns the application's single RTSP player and serializes stream changes.
class RtspService {
  RtspService._() {
    player = Player();
    videoController = VideoController(player);
    _configureNativePlayer();
    _loadAudioPreferences();
    _bufferingSubscription = player.stream.buffering.listen(_onBuffering);
    _playingSubscription = player.stream.playing.listen(_onPlaying);
    _completedSubscription = player.stream.completed.listen(_onCompleted);
    _errorSubscription = player.stream.error.listen(_onError);
    _widthSubscription = player.stream.width.listen((_) => _updateResolution());
    _heightSubscription = player.stream.height.listen(
      (_) => _updateResolution(),
    );
  }

  static RtspService? _instance;

  static RtspService get instance => _instance ??= RtspService._();

  static Future<void> shutdownIfCreated() async {
    await _instance?._shutdown();
    _instance = null;
  }

  static Future<void> stopIfCreated() async {
    await _instance?._stop();
  }

  static const String _mutedPrefKey = 'stream_muted';
  static const String _volumePrefKey = 'stream_volume';

  static final RegExp _credentialUriPattern = RegExp(
    r'([a-zA-Z][a-zA-Z0-9+.-]*://)([^/\s@]+)@',
  );

  /// Redacts embedded user:pass credentials from URLs in player error strings.
  static String sanitizeErrorMessage(String message) {
    return message.trim().replaceAllMapped(
      _credentialUriPattern,
      (match) => '${match.group(1)}***@',
    );
  }

  late final Player player;
  late final VideoController videoController;
  late final StreamSubscription<bool> _bufferingSubscription;
  late final StreamSubscription<bool> _playingSubscription;
  late final StreamSubscription<bool> _completedSubscription;
  late final StreamSubscription<String> _errorSubscription;
  late final StreamSubscription<int?> _widthSubscription;
  late final StreamSubscription<int?> _heightSubscription;

  final ValueNotifier<StreamState> _state = ValueNotifier<StreamState>(
    const StreamState.idle(),
  );
  final ValueNotifier<bool> _muted = ValueNotifier<bool>(false);
  final ValueNotifier<double> _volume = ValueNotifier<double>(100);
  final ValueNotifier<Size?> _resolution = ValueNotifier<Size?>(null);
  final ValueNotifier<RecordingState> _recording =
      ValueNotifier<RecordingState>(const RecordingState.idle());

  ValueListenable<StreamState> get stateListenable => _state;
  StreamState get state => _state.value;

  ValueListenable<bool> get mutedListenable => _muted;
  bool get muted => _muted.value;

  ValueListenable<double> get volumeListenable => _volume;
  double get volume => _volume.value;

  ValueListenable<Size?> get resolutionListenable => _resolution;
  Size? get resolution => _resolution.value;

  ValueListenable<RecordingState> get recordingListenable => _recording;
  RecordingState get recording => _recording.value;

  static const _connectTimeout = Duration(seconds: 15);
  static const _stallThreshold = Duration(seconds: 12);
  static const _recoveryCooldown = Duration(seconds: 30);

  Future<void> _operations = Future<void>.value();
  Timer? _connectTimer;
  Timer? _stallTimer;
  Timer? _reconnectTimer;
  DateTime? _lastRecovery;
  String? _requestedUrl;
  String? _currentUrl;
  bool _closing = false;
  bool _disposed = false;

  double get _effectiveVolume => _muted.value ? 0 : _volume.value;

  void _configureNativePlayer() {
    final platform = player.platform;
    if (platform is NativePlayer) {
      unawaited(
        Future(() async {
          try {
            // Prefer TCP transport for RTSP to avoid UDP packet loss / gray frames.
            await platform.setProperty('rtsp-transport', 'tcp');
            await platform.setProperty('network-timeout', '10');
          } catch (error) {
            debugPrint('Could not apply RTSP player options: $error');
          }
        }),
      );
    }
  }

  void _loadAudioPreferences() {
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) async {
            if (_closing || _disposed) return;
            final savedMuted = prefs.getBool(_mutedPrefKey) ?? false;
            final savedVolume = (prefs.getDouble(_volumePrefKey) ?? 100).clamp(
              0.0,
              100.0,
            );
            _muted.value = savedMuted;
            _volume.value = savedVolume;
            await player.setVolume(_effectiveVolume);
          })
          .catchError((Object _) {}),
    );
  }

  Future<void> open(String url) {
    _requestedUrl = url;
    return _enqueueOpen(url);
  }

  Future<void> reconnect() {
    final url = _requestedUrl;
    if (url == null || _closing || _disposed) return Future<void>.value();
    _setState(const StreamState(status: StreamStatus.reconnecting));
    return _enqueueOpen(url, force: true);
  }

  Future<void> toggleMute() => setMuted(!_muted.value);

  Future<void> setMuted(bool muted) async {
    if (_closing || _disposed) return;
    _muted.value = muted;
    if (!muted && _volume.value <= 0) {
      _volume.value = 100;
    }
    try {
      await player.setVolume(_effectiveVolume);
    } catch (error) {
      debugPrint('Unable to update player volume (${error.runtimeType}).');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_mutedPrefKey, muted);
      await prefs.setDouble(_volumePrefKey, _volume.value);
    } catch (_) {}
  }

  Future<void> setVolume(double value) async {
    if (_closing || _disposed) return;
    final clamped = value.clamp(0.0, 100.0);
    _volume.value = clamped;
    _muted.value = clamped <= 0;
    try {
      await player.setVolume(_effectiveVolume);
    } catch (error) {
      debugPrint('Unable to update player volume (${error.runtimeType}).');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_volumePrefKey, clamped);
      await prefs.setBool(_mutedPrefKey, _muted.value);
    } catch (_) {}
  }

  Future<Uint8List?> takeSnapshot() async {
    if (_closing || _disposed || _currentUrl == null) return null;
    try {
      return await player.screenshot(format: 'image/png');
    } catch (error) {
      debugPrint('Unable to capture snapshot (${error.runtimeType}).');
      return null;
    }
  }

  /// Starts lossless remux recording of the active stream using libmpv's
  /// `stream-record` property. Returns the output file path on success.
  Future<String?> startRecording(String cameraName) async {
    if (_closing || _disposed || _currentUrl == null) return null;
    if (_recording.value.isRecording) return _recording.value.outputPath;
    final platform = player.platform;
    if (platform is! NativePlayer) return null;

    final file = await RecordingService.prepareRecordingFile(
      cameraName: cameraName,
    );
    await platform.setProperty('stream-record', file.path);
    _recording.value = RecordingState(
      isRecording: true,
      outputPath: file.path,
      startedAt: DateTime.now(),
    );
    return file.path;
  }

  /// Stops active recording and returns the saved file path (if any).
  Future<String?> stopRecording() async {
    final activePath = _recording.value.outputPath;
    if (!_recording.value.isRecording) return null;
    final platform = player.platform;
    try {
      if (platform is NativePlayer) {
        await platform.setProperty('stream-record', '');
      }
    } catch (error) {
      debugPrint('Error stopping stream recording: $error');
    } finally {
      if (!_disposed) {
        _recording.value = const RecordingState.idle();
      }
    }
    return activePath;
  }

  Future<void> _enqueueOpen(String url, {bool force = false}) {
    _operations = _operations
        .catchError((Object _) {})
        .then((_) async {
          if (_closing ||
              _requestedUrl != url ||
              (!force && _currentUrl == url)) {
            return;
          }
          await stopRecording();
          _cancelTimers();
          _setResolution(null);
          _setState(
            StreamState(
              status: force
                  ? StreamStatus.reconnecting
                  : StreamStatus.connecting,
            ),
          );
          if (_currentUrl != null || force) {
            await player.stop();
            _currentUrl = null;
          }
          _startConnectTimer(url);
          await player.open(Media(url));
          await player.setVolume(_effectiveVolume);
          _currentUrl = url;
        })
        .catchError((Object error, StackTrace stackTrace) {
          _cancelConnectTimer();
          debugPrint('Unable to open camera stream (${error.runtimeType}).');
          _setState(
            const StreamState(
              status: StreamStatus.error,
              errorMessage: 'Unable to connect to camera stream.',
            ),
          );
        });
    return _operations;
  }

  Future<void> _stop() {
    _requestedUrl = null;
    _cancelTimers();
    _setResolution(null);
    _setState(const StreamState.idle());
    _operations = _operations.catchError((Object _) {}).then((_) async {
      await stopRecording();
      if (_closing || _currentUrl == null) return;
      await player.stop();
      _currentUrl = null;
    });
    return _operations;
  }

  Future<void> _shutdown() async {
    if (_disposed) return;
    _closing = true;
    _requestedUrl = null;
    _currentUrl = null;
    _cancelTimers();

    await Future.wait([
      _bufferingSubscription.cancel(),
      _playingSubscription.cancel(),
      _completedSubscription.cancel(),
      _errorSubscription.cancel(),
      _widthSubscription.cancel(),
      _heightSubscription.cancel(),
    ]);

    try {
      await stopRecording();
      // Dispose directly instead of waiting on queued opens or a redundant stop().
      await player.dispose();
    } finally {
      _state.dispose();
      _muted.dispose();
      _volume.dispose();
      _resolution.dispose();
      _recording.dispose();
      _disposed = true;
    }
  }

  void _startConnectTimer(String url) {
    _cancelConnectTimer();
    _connectTimer = Timer(_connectTimeout, () {
      if (_closing || _disposed || _requestedUrl != url) return;
      if (_state.value.status == StreamStatus.connecting ||
          _state.value.status == StreamStatus.reconnecting) {
        _setState(
          const StreamState(
            status: StreamStatus.error,
            errorMessage:
                'Connection timed out. Check that the camera is online and reachable.',
          ),
        );
      }
    });
  }

  void _cancelConnectTimer() {
    _connectTimer?.cancel();
    _connectTimer = null;
  }

  void _cancelTimers() {
    _cancelConnectTimer();
    _stallTimer?.cancel();
    _stallTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _setState(StreamState next) {
    if (_disposed || _closing) return;
    if (_state.value.status == next.status &&
        _state.value.errorMessage == next.errorMessage) {
      return;
    }
    _state.value = next;
  }

  void _setResolution(Size? next) {
    if (_disposed || _closing) return;
    if (_resolution.value == next) return;
    _resolution.value = next;
  }

  void _updateResolution() {
    if (_closing || _disposed || _requestedUrl == null) return;
    final w = player.state.width;
    final h = player.state.height;
    if (w != null && h != null && w > 0 && h > 0) {
      _setResolution(Size(w.toDouble(), h.toDouble()));
    }
  }

  void _onPlaying(bool playing) {
    if (_closing || _requestedUrl == null) return;
    if (playing && !player.state.buffering) {
      _cancelConnectTimer();
      _setState(const StreamState(status: StreamStatus.playing));
      _updateResolution();
    }
  }

  void _onCompleted(bool completed) {
    if (!completed || _closing || _disposed || _requestedUrl == null) return;
    debugPrint('Camera stream ended unexpectedly; scheduling reconnect.');
    _scheduleRecovery(reason: 'stream ended');
  }

  void _onError(String message) {
    if (_closing || _requestedUrl == null || message.trim().isEmpty) return;
    _cancelConnectTimer();
    _setResolution(null);
    final sanitized = sanitizeErrorMessage(message);
    debugPrint('RTSP player error: $sanitized');
    _setState(
      StreamState(
        status: StreamStatus.error,
        errorMessage: 'Stream error: $sanitized',
      ),
    );
  }

  void _onBuffering(bool buffering) {
    _stallTimer?.cancel();
    _stallTimer = null;
    if (_requestedUrl == null || _closing) return;

    if (!buffering) {
      if (player.state.playing) {
        _cancelConnectTimer();
        _setState(const StreamState(status: StreamStatus.playing));
      }
      return;
    }

    if (_state.value.status != StreamStatus.connecting &&
        _state.value.status != StreamStatus.reconnecting) {
      _setState(const StreamState(status: StreamStatus.buffering));
    }
    _stallTimer = Timer(_stallThreshold, _recoverStalledStream);
  }

  void _recoverStalledStream() {
    if (_closing || _disposed || !player.state.buffering) return;
    _scheduleRecovery(reason: 'prolonged buffering');
  }

  void _scheduleRecovery({required String reason}) {
    final url = _requestedUrl;
    if (url == null || _closing || _disposed) return;

    final now = DateTime.now();
    final lastRecovery = _lastRecovery;
    if (lastRecovery != null) {
      final elapsed = now.difference(lastRecovery);
      if (elapsed < _recoveryCooldown) {
        _setState(const StreamState(status: StreamStatus.reconnecting));
        _reconnectTimer?.cancel();
        _reconnectTimer = Timer(
          _recoveryCooldown - elapsed,
          () => _scheduleRecovery(reason: reason),
        );
        return;
      }
    }

    _lastRecovery = now;
    debugPrint('Reconnecting camera stream after $reason.');
    unawaited(_enqueueOpen(url, force: true));
  }
}
