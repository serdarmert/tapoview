# TapoVision

Windows desktop RTSP camera monitoring application built with Flutter and `media_kit`.

## Features

- **RTSP Live Streaming** via `media_kit` / `media_kit_video` with stall recovery and live status indicators (`LIVE`, `CONNECTING`, `BUFFERING`, `RECONNECTING`, `OFFLINE`).
- **Camera Management**: Add, edit, and remove cameras with configurable host/IP (IPv4, hostname, or IPv6), port, and stream path (`stream1` / `stream2`).
- **Secure Credential Storage**: Non-sensitive metadata is persisted in `SharedPreferences`; usernames and passwords are stored in `FlutterSecureStorage`.
- **Desktop Window Persistence**: Remembers window size and position across launches while guarding against minimized/off-screen bounds.

## Development

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```
