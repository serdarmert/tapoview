import 'package:shared_preferences/shared_preferences.dart';

class WindowStateModel {
  final double width;
  final double height;
  final double left;
  final double top;

  WindowStateModel({
    required this.width,
    required this.height,
    required this.left,
    required this.top,
  });
}

class WindowService {
  static Future<void> initialize() async {
    await SharedPreferences.getInstance();
  }

  static Future<void> saveWindowState({
    required double width,
    required double height,
    required double left,
    required double top,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setDouble("window_width", width);
    await prefs.setDouble("window_height", height);
    await prefs.setDouble("window_left", left);
    await prefs.setDouble("window_top", top);
  }

  static Future<WindowStateModel> loadWindowState() async {
    final prefs = await SharedPreferences.getInstance();

    return WindowStateModel(
      width: prefs.getDouble("window_width") ?? 1280,
      height: prefs.getDouble("window_height") ?? 720,
      left: prefs.getDouble("window_left") ?? 100,
      top: prefs.getDouble("window_top") ?? 100,
    );
  }
}