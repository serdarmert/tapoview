import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/camera_model.dart';

class CameraStorage {
  static const String storageKey = 'camera_list';
  static const String lastSelectedKey = 'last_selected_camera_id';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static Future<String?> loadLastSelectedCameraId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(lastSelectedKey);
  }

  static Future<void> saveLastSelectedCameraId(String? cameraId) async {
    final prefs = await SharedPreferences.getInstance();
    if (cameraId == null || cameraId.isEmpty) {
      await prefs.remove(lastSelectedKey);
    } else {
      await prefs.setString(lastSelectedKey, cameraId);
    }
  }

  static List<Map<String, dynamic>> _decodeCameraEntries(String? jsonString) {
    if (jsonString == null || jsonString.isEmpty) return const [];
    final decoded = jsonDecode(jsonString);
    if (decoded is! List) return const [];
    return decoded.whereType<Map<String, dynamic>>().toList();
  }

  static Future<List<CameraModel>> loadCameras() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(storageKey);
    final decoded = _decodeCameraEntries(jsonString);
    if (decoded.isEmpty) return [];

    final cameras = await Future.wait<CameraModel>(
      decoded.map((entry) async {
        final id = entry['id'] as String? ?? '';
        final legacyUsername = entry['username'] as String? ?? '';
        final legacyPassword = entry['password'] as String? ?? '';
        final hasLegacyCredentials =
            legacyUsername.isNotEmpty || legacyPassword.isNotEmpty;

        // Move credentials written by earlier versions out of preferences.
        if (hasLegacyCredentials) {
          await _writeCredentials(id, legacyUsername, legacyPassword);
        }

        final credentials = hasLegacyCredentials
            ? (legacyUsername, legacyPassword)
            : await (
                _secureStorage.read(key: _usernameKey(id)),
                _secureStorage.read(key: _passwordKey(id)),
              ).wait;

        final base = CameraModel.fromJson(entry);
        return base.copyWith(
          username: credentials.$1 ?? legacyUsername,
          password: credentials.$2 ?? legacyPassword,
        );
      }),
    );

    if (decoded.any(
      (entry) =>
          (entry['username'] as String? ?? '').isNotEmpty ||
          (entry['password'] as String? ?? '').isNotEmpty,
    )) {
      await prefs.setString(
        storageKey,
        jsonEncode(cameras.map((camera) => camera.toJson()).toList()),
      );
    }

    return cameras;
  }

  static Future<void> saveCameras(List<CameraModel> cameras) async {
    final prefs = await SharedPreferences.getInstance();

    final previousJson = prefs.getString(storageKey);
    Set<String> previousIds;
    try {
      previousIds = _decodeCameraEntries(previousJson)
          .map((entry) => entry['id'] as String? ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      previousIds = <String>{};
    }

    await Future.wait(
      cameras.map(
        (camera) =>
            _writeCredentials(camera.id, camera.username, camera.password),
      ),
    );

    final currentIds = cameras.map((camera) => camera.id).toSet();
    await Future.wait(
      previousIds.difference(currentIds).map(_deleteCredentials),
    );

    final jsonString = jsonEncode(
      cameras.map((camera) => camera.toJson()).toList(),
    );

    await prefs.setString(storageKey, jsonString);
  }

  static String _usernameKey(String id) => 'camera_${id}_username';
  static String _passwordKey(String id) => 'camera_${id}_password';

  static Future<void> _writeCredentials(
    String id,
    String username,
    String password,
  ) async {
    if (id.isEmpty) return;
    await (
      _secureStorage.write(key: _usernameKey(id), value: username),
      _secureStorage.write(key: _passwordKey(id), value: password),
    ).wait;
  }

  static Future<void> _deleteCredentials(String id) async {
    await (
      _secureStorage.delete(key: _usernameKey(id)),
      _secureStorage.delete(key: _passwordKey(id)),
    ).wait;
  }
}
