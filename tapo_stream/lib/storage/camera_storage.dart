import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/camera_model.dart';

class CameraStorage {
  static const String storageKey = 'camera_list';

  static Future<List<CameraModel>> loadCameras() async {
    final prefs = await SharedPreferences.getInstance();

    final jsonString = prefs.getString(storageKey);

    if (jsonString == null || jsonString.isEmpty) {
      return [];
    }

    final List<dynamic> decoded =
        jsonDecode(jsonString);

    return decoded
        .map(
          (e) => CameraModel.fromJson(
            e,
          ),
        )
        .toList();
  }

  static Future<void> saveCameras(
    List<CameraModel> cameras,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final jsonString = jsonEncode(
      cameras
          .map(
            (camera) => camera.toJson(),
          )
          .toList(),
    );

    await prefs.setString(
      storageKey,
      jsonString,
    );
  }
}