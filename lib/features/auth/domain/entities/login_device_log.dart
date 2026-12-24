class LoginDeviceLog {
  const LoginDeviceLog({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.deviceName,
    required this.deviceModel,
    required this.platform,
    required this.loginAt,
    this.eventType = 'login',
  });

  final String id;
  final String userId;
  final String userName;
  final String userEmail;
  final String deviceName;
  final String deviceModel;
  final String platform;
  final DateTime loginAt;
  final String eventType;

  bool get isLogout => eventType.toLowerCase() == 'logout';

  Map<String, dynamic> toLocalJson() => {
    'id': id,
    'user_id': userId,
    'user_name': userName,
    'user_email': userEmail,
    'device_name': deviceName,
    'device_model': deviceModel,
    'platform': platform,
    'event_type': eventType,
    'login_at': loginAt.toUtc().toIso8601String(),
  };

  Map<String, dynamic> toInsertMap() => {
    'user_id': userId,
    'user_name': userName,
    'user_email': userEmail,
    'device_name': deviceName,
    'device_model': deviceModel,
    'platform': platform,
    'event_type': eventType,
    'login_at': loginAt.toUtc().toIso8601String(),
  };

  factory LoginDeviceLog.fromMap(Map<String, dynamic> map) => LoginDeviceLog(
    id: (map['id'] ?? '').toString(),
    userId: (map['user_id'] ?? '').toString(),
    userName: (map['user_name'] ?? 'Student').toString(),
    userEmail: (map['user_email'] ?? '').toString(),
    deviceName: (map['device_name'] ?? 'Unknown device').toString(),
    deviceModel: (map['device_model'] ?? 'Unknown model').toString(),
    platform: (map['platform'] ?? 'Unknown OS').toString(),
    eventType: (map['event_type'] ?? 'login').toString(),
    loginAt:
        DateTime.tryParse((map['login_at'] ?? '').toString())?.toLocal() ??
        DateTime.now(),
  );
}
