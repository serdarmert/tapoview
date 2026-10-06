class CameraModel {
  final String id;
  final String name;
  final String ipAddress;
  final String username;
  final String password;

  const CameraModel({
    required this.id,
    required this.name,
    required this.ipAddress,
    required this.username,
    required this.password,
  });

  String get rtspUrl {
    return 'rtsp://$username:$password@$ipAddress:554/stream1';
  }

  factory CameraModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return CameraModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      ipAddress: json['ipAddress'] ?? '',
      username: json['username'] ?? '',
      password: json['password'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'ipAddress': ipAddress,
      'username': username,
      'password': password,
    };
  }
}