import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapovision/controllers/camera_controller.dart';
import 'package:tapovision/models/camera_model.dart';
import 'package:tapovision/screens/splash_screen.dart';
import 'package:tapovision/services/recording_service.dart';
import 'package:tapovision/services/rtsp_service.dart';
import 'package:tapovision/services/snapshot_service.dart';

void main() {
  group('CameraModel', () {
    test('escapes RTSP credentials in the stream URL', () {
      const camera = CameraModel(
        id: 'front-door',
        name: 'Front door',
        ipAddress: '192.168.1.20',
        username: 'camera user',
        password: 'p@ss:word',
      );

      expect(
        camera.rtspUrl,
        'rtsp://camera%20user:p%40ss%3Aword@192.168.1.20:554/stream1',
      );
      expect(camera.displayEndpoint, '192.168.1.20:554/stream1');
    });

    test('parses IPv4 host:port without wrapping in IPv6 brackets', () {
      const camera = CameraModel(
        id: 'garage',
        name: 'Garage',
        ipAddress: '192.168.1.30:8554',
        username: 'admin',
        password: 'secret',
      );

      expect(camera.rtspUrl, 'rtsp://admin:secret@192.168.1.30:8554/stream1');
      expect(camera.displayEndpoint, '192.168.1.30:8554/stream1');
    });

    test('wraps bare IPv6 address and preserves bracketed IPv6 with port', () {
      const bareV6 = CameraModel(
        id: 'v6-bare',
        name: 'V6 Bare',
        ipAddress: 'fe80::1',
        port: 554,
        streamPath: 'stream2',
        username: '',
        password: '',
      );
      expect(bareV6.rtspUrl, 'rtsp://[fe80::1]:554/stream2');

      const bracketedV6 = CameraModel(
        id: 'v6-port',
        name: 'V6 Port',
        ipAddress: '[::1]:8554',
        username: 'u',
        password: 'p',
      );
      expect(bracketedV6.rtspUrl, 'rtsp://u:p@[::1]:8554/stream1');
    });

    test('sanitizes accidental scheme and trailing path from host input', () {
      expect(
        CameraModel.sanitizeHostInput('  rtsp://192.168.1.20:554/stream1  '),
        '192.168.1.20:554',
      );
      expect(CameraModel.sanitizeHostInput('192.168.1.20/'), '192.168.1.20');
      expect(CameraModel.sanitizeHostInput('fe80::1'), 'fe80::1');
    });

    test('serializes and deserializes port and streamPath without secrets', () {
      const original = CameraModel(
        id: 'cam-1',
        name: 'Backyard',
        ipAddress: '10.0.0.5',
        port: 8554,
        streamPath: '/stream2',
        username: 'u',
        password: 'secret',
      );

      final json = original.toJson();
      expect(json.containsKey('username'), isFalse);
      expect(json.containsKey('password'), isFalse);
      expect(json['port'], 8554);
      expect(json['streamPath'], 'stream2');

      final restored = CameraModel.fromJson(json);
      expect(restored.id, original.id);
      expect(restored.port, 8554);
      expect(restored.streamPath, 'stream2');
    });
  });

  group('RtspService', () {
    test('redacts embedded credentials from error messages', () {
      expect(
        RtspService.sanitizeErrorMessage(
          'Failed to open rtsp://admin:super%40secret@192.168.1.20:554/stream1.',
        ),
        'Failed to open rtsp://***@192.168.1.20:554/stream1.',
      );
      expect(
        RtspService.sanitizeErrorMessage('Connection refused'),
        'Connection refused',
      );
    });
  });

  group('SnapshotService', () {
    test('builds sanitized timestamped PNG filenames', () {
      final ts = DateTime(2026, 3, 5, 9, 4, 7);
      expect(
        SnapshotService.buildFilename('Front Door / Porch!', ts),
        'Front_Door_Porch_20260305_090407.png',
      );
      expect(
        SnapshotService.buildFilename('   ', ts),
        'camera_20260305_090407.png',
      );
    });
  });

  group('RecordingService', () {
    test('builds sanitized timestamped MKV filenames', () {
      final ts = DateTime(2026, 12, 11, 18, 30, 5);
      expect(
        RecordingService.buildFilename('Backyard Cam #2', ts),
        'Backyard_Cam_2_20261211_183005.mkv',
      );
      expect(
        RecordingService.buildFilename('', ts),
        'camera_20261211_183005.mkv',
      );
    });
  });

  group('CameraController', () {
    const cam1 = CameraModel(
      id: '1',
      name: 'Living Room',
      ipAddress: '192.168.1.10',
      username: 'u',
      password: 'p',
    );
    const cam2 = CameraModel(
      id: '2',
      name: 'Driveway',
      ipAddress: '192.168.1.11',
      username: 'u',
      password: 'p',
    );
    const cam3 = CameraModel(
      id: '3',
      name: 'Garden',
      ipAddress: '192.168.1.12',
      username: 'u',
      password: 'p',
    );

    test(
      'restores last selected camera and cycles with next/previous',
      () async {
        String? savedSelection;
        final controller = CameraController(
          loadCameras: () async => [cam1, cam2],
          saveCameras: (_) async {},
          loadLastSelectedId: () async => '2',
          saveLastSelectedId: (id) async => savedSelection = id,
          stopStream: () async {},
        );

        await controller.loadCameras();

        expect(controller.loading, isFalse);
        expect(controller.loadError, isNull);
        expect(controller.cameras.length, 2);
        expect(controller.selectedCamera?.id, '2');

        controller.selectNext();
        expect(controller.selectedCamera?.id, '1');
        expect(savedSelection, '1');

        controller.selectPrevious();
        expect(controller.selectedCamera?.id, '2');
        expect(savedSelection, '2');

        controller.dispose();
      },
    );

    test('reorders cameras and reverts on persistence failure', () async {
      var persistedOrder = <String>[];
      var shouldFail = false;

      final controller = CameraController(
        loadCameras: () async => [cam1, cam2, cam3],
        saveCameras: (list) async {
          if (shouldFail) throw Exception('write error');
          persistedOrder = list.map((c) => c.id).toList();
        },
        loadLastSelectedId: () async => null,
        saveLastSelectedId: (_) async {},
        stopStream: () async {},
      );

      await controller.loadCameras();

      expect(await controller.reorderCameras(0, 2), isNull);
      expect(controller.cameras.map((c) => c.id).toList(), ['2', '3', '1']);
      expect(persistedOrder, ['2', '3', '1']);

      shouldFail = true;
      final error = await controller.reorderCameras(2, 0);
      expect(error, isNotNull);
      expect(controller.cameras.map((c) => c.id).toList(), ['2', '3', '1']);

      controller.dispose();
    });

    test(
      'adds, updates, and deletes cameras and stops stream when empty',
      () async {
        var persisted = <CameraModel>[];
        var stopCalls = 0;

        final controller = CameraController(
          loadCameras: () async => [],
          saveCameras: (list) async => persisted = List.of(list),
          loadLastSelectedId: () async => null,
          saveLastSelectedId: (_) async {},
          stopStream: () async => stopCalls++,
        );

        await controller.loadCameras();
        expect(controller.selectedCamera, isNull);

        expect(await controller.addCamera(cam1), isNull);
        expect(controller.selectedCamera?.id, '1');
        expect(persisted.length, 1);

        final renamed = cam1.copyWith(name: 'Porch');
        expect(await controller.updateCamera(renamed), isNull);
        expect(controller.selectedCamera?.name, 'Porch');

        expect(await controller.deleteCamera(renamed), isNull);
        expect(controller.cameras, isEmpty);
        expect(controller.selectedCamera, isNull);
        expect(stopCalls, 1);
        controller.dispose();
      },
    );

    test(
      'returns error message and keeps previous state when save fails',
      () async {
        final controller = CameraController(
          loadCameras: () async => [cam1],
          saveCameras: (_) async => throw Exception('disk full'),
          loadLastSelectedId: () async => null,
          saveLastSelectedId: (_) async {},
          stopStream: () async {},
        );

        await controller.loadCameras();
        final error = await controller.addCamera(cam2);

        expect(error, isNotNull);
        expect(controller.cameras.length, 1);
        controller.dispose();
      },
    );
  });

  group('SplashScreen', () {
    testWidgets('cancels navigation timer safely when disposed early', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SplashScreen(nextScreen: Scaffold(body: Text('Next'))),
        ),
      );

      // Dispose SplashScreen before the navigation timer fires.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('Next'), findsNothing);
    });

    testWidgets('skips immediately when tapped', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SplashScreen(
            duration: Duration(seconds: 10),
            nextScreen: Scaffold(body: Text('Next')),
          ),
        ),
      );

      await tester.tap(find.byType(SplashScreen));
      await tester.pumpAndSettle();

      expect(find.text('Next'), findsOneWidget);
    });
  });
}
