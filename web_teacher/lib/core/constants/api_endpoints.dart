import 'package:flutter/foundation.dart' show kIsWeb;

class ApiEndpoints {
  /// Địa chỉ server Django dùng chung với Mobile và Student Web.
  /// 1. Ưu tiên `--dart-define=API_BASE=...` hoặc `--dart-define=API_BASE_URL=...`.
  /// 2. Khi được Django phục vụ trực tiếp trên cùng cổng 8000, dùng `Uri.base.origin`.
  /// 3. Mặc định khi chạy `flutter run -d chrome` là `http://127.0.0.1:8000`.
  static final String baseUrl = _resolve();

  /// Tuỳ chọn truyền Google OAuth Web Client ID qua `--dart-define=GOOGLE_CLIENT_ID=...`.
  /// Nếu bỏ trống, web sẽ tự lấy từ backend `/api/users/google/config/`.
  static const String _googleClientIdOverride = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static const String _googleServerClientIdOverride = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  static String resolveGoogleOAuthClientId() {
    if (_googleClientIdOverride.trim().isNotEmpty) {
      return _googleClientIdOverride.trim();
    }
    return _googleServerClientIdOverride.trim();
  }

  static String _resolve() {
    const apiBase = String.fromEnvironment('API_BASE');
    if (apiBase.isNotEmpty) {
      return apiBase.endsWith('/') ? apiBase.substring(0, apiBase.length - 1) : apiBase;
    }
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) {
      return fromEnv.endsWith('/') ? fromEnv.substring(0, fromEnv.length - 1) : fromEnv;
    }
    if (kIsWeb &&
        (Uri.base.scheme == 'http' || Uri.base.scheme == 'https') &&
        Uri.base.port == 8000) {
      return Uri.base.origin;
    }
    return 'http://127.0.0.1:8000';
  }
}
