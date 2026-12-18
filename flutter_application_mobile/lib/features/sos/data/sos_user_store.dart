import 'package:shared_preferences/shared_preferences.dart';

/// Lưu thông tin người dùng gần nhất để có thể mở SOS khẩn cấp khi app
/// được kích hoạt từ nền (CadeBot) ngay cả khi không còn ngữ cảnh đăng nhập.
class SosUserStore {
  static const _userIdKey = 'sos_last_user_id_v1';
  static const _userNameKey = 'sos_last_user_name_v1';

  Future<void> save({required String userId, required String userName}) async {
    if (userId.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userIdKey, userId.trim());
    await prefs.setString(_userNameKey, userName.trim());
  }

  Future<({String userId, String userName})?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = (prefs.getString(_userIdKey) ?? '').trim();
    if (userId.isEmpty) return null;
    final userName = (prefs.getString(_userNameKey) ?? '').trim();
    return (userId: userId, userName: userName.isEmpty ? 'Người dùng' : userName);
  }
}
