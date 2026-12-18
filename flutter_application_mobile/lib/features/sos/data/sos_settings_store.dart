import 'package:shared_preferences/shared_preferences.dart';

/// Cấu hình người dùng cho tính năng SOS.
///
/// Hai trường [contactPhone] và [emergencyMessage] hiện được để trống theo
/// yêu cầu. Khi nhà trường cung cấp số điện thoại, chỉ cần nhập vào màn hình
/// "Chia sẻ ngoại tuyến"; không cần sửa code.
class SosSettings {
  const SosSettings({
    this.offlineEnabled = false,
    this.contactPhone = '',
    this.emergencyMessage = '',
    this.autoSosEnabled = true,
    this.autoShakeEnabled = true,
    this.autoVoiceEnabled = true,
  });

  final bool offlineEnabled;
  final String contactPhone;
  final String emergencyMessage;

  /// Công tắc tổng cho toàn bộ tính năng SOS tự động (lắc máy + giọng nói).
  final bool autoSosEnabled;

  /// Tự kích hoạt SOS khi lắc máy liên tiếp.
  final bool autoShakeEnabled;

  /// Tự kích hoạt SOS khi nghe thấy câu lệnh khẩn cấp.
  final bool autoVoiceEnabled;

  SosSettings copyWith({
    bool? offlineEnabled,
    String? contactPhone,
    String? emergencyMessage,
    bool? autoSosEnabled,
    bool? autoShakeEnabled,
    bool? autoVoiceEnabled,
  }) {
    return SosSettings(
      offlineEnabled: offlineEnabled ?? this.offlineEnabled,
      contactPhone: contactPhone ?? this.contactPhone,
      emergencyMessage: emergencyMessage ?? this.emergencyMessage,
      autoSosEnabled: autoSosEnabled ?? this.autoSosEnabled,
      autoShakeEnabled: autoShakeEnabled ?? this.autoShakeEnabled,
      autoVoiceEnabled: autoVoiceEnabled ?? this.autoVoiceEnabled,
    );
  }
}

/// Lưu các thiết lập SOS cục bộ bằng SharedPreferences.
///
/// Tên khóa được giữ khớp với hằng số bên Android
/// (`CadeBotWakeWordService.KEY_*`) để service nền đọc được cùng cấu hình.
class SosSettingsStore {
  static const _seenPermissionIntroKey = 'sos_permission_intro_seen_v1';
  static const _offlineEnabledKey = 'sos_offline_enabled_v1';
  static const _contactPhoneKey = 'sos_contact_phone_v1';
  static const _emergencyMessageKey = 'sos_emergency_message_v1';
  static const _autoSosEnabledKey = 'sos_auto_enabled_v1';
  static const _autoShakeEnabledKey = 'sos_auto_shake_enabled_v1';
  static const _autoVoiceEnabledKey = 'sos_auto_voice_enabled_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> hasSeenPermissionIntro() async {
    final prefs = await _prefs;
    return prefs.getBool(_seenPermissionIntroKey) ?? false;
  }

  Future<void> markPermissionIntroSeen() async {
    final prefs = await _prefs;
    await prefs.setBool(_seenPermissionIntroKey, true);
  }

  Future<SosSettings> load() async {
    final prefs = await _prefs;
    return SosSettings(
      offlineEnabled: prefs.getBool(_offlineEnabledKey) ?? false,
      contactPhone: prefs.getString(_contactPhoneKey) ?? '',
      emergencyMessage: prefs.getString(_emergencyMessageKey) ?? '',
      autoSosEnabled: prefs.getBool(_autoSosEnabledKey) ?? true,
      autoShakeEnabled: prefs.getBool(_autoShakeEnabledKey) ?? true,
      autoVoiceEnabled: prefs.getBool(_autoVoiceEnabledKey) ?? true,
    );
  }

  Future<void> save(SosSettings settings) async {
    final prefs = await _prefs;
    await prefs.setBool(_offlineEnabledKey, settings.offlineEnabled);
    await prefs.setString(_contactPhoneKey, settings.contactPhone.trim());
    await prefs.setString(
      _emergencyMessageKey,
      settings.emergencyMessage.trim(),
    );
    await prefs.setBool(_autoSosEnabledKey, settings.autoSosEnabled);
    await prefs.setBool(_autoShakeEnabledKey, settings.autoShakeEnabled);
    await prefs.setBool(_autoVoiceEnabledKey, settings.autoVoiceEnabled);
  }
}
