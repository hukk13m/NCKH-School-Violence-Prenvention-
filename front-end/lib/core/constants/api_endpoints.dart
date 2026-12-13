import 'package:flutter/foundation.dart' show kIsWeb;

class ApiEndpoints {
  /// Địa chỉ server Django.
  /// 1. Có `--dart-define=API_BASE_URL=...` thì dùng giá trị đó (vd. khi chạy `flutter run` ở cổng khác).
  /// 2. Bản web do chính Django phục vụ: dùng địa chỉ của trang đang mở, nên mở bằng 127.0.0.1,
  ///    localhost hay IP trong mạng LAN đều gọi đúng server và không phải gọi chéo nguồn (CORS).
  /// 3. Còn lại (app máy tính/điện thoại): http://localhost:8000.
  static final String baseUrl = _resolve();

  static String _resolve() {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    if (kIsWeb && (Uri.base.scheme == 'http' || Uri.base.scheme == 'https')) return Uri.base.origin;
    return 'http://localhost:8000';
  }
}
