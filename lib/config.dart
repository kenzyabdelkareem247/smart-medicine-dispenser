// lib/config.dart
// ─── Edit these values to match your Firebase project ───────
class AppConfig {
  static const String firebaseHost =
      'smart-medicine-dispenser-a1d81-default-rtdb.firebaseio.com';
  static const String dbSecret =
      'Dkfd1GZL83CQbDhp4vnwyPchruhhNqRKBqX20sMJ';
  static const String deviceId = 'dispenser_001';
  static const int dispenserCapacity = 13;

  // Firebase REST base URL
  static String dbUrl(String path) =>
      'https://$firebaseHost/dispensers/$deviceId$path.json?auth=$dbSecret';
}

// ─── User roles ──────────────────────────────────────────────
enum UserRole { caregiver, doctor }

extension UserRoleExt on UserRole {
  String get label => this == UserRole.caregiver ? 'Caregiver' : 'Doctor';
  String get emoji => this == UserRole.caregiver ? '👩‍⚕️' : '👨‍⚕️';
  bool get canWrite => this == UserRole.caregiver;
}
