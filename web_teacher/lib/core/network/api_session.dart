import 'package:http/http.dart' as http;

import '../constants/api_endpoints.dart';

/// Lỗi phiên đăng nhập (token thiếu / hết hạn / bị thu hồi): giao diện nên đưa về màn đăng nhập.
class SessionExpiredException implements Exception {
  const SessionExpiredException([this.message = 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.']);
  final String message;
  @override
  String toString() => message;
}

/// Giữ token đăng nhập trong bộ nhớ và tạo header cho mọi lời gọi API.
/// Backend xác định người dùng và quyền từ token, không tin user_id / role do app gửi lên.
class ApiSession {
  ApiSession._();
  static final ApiSession instance = ApiSession._();

  /// Thời gian chờ tối đa của một lời gọi API.
  static const Duration timeout = Duration(seconds: 30);

  String? _token;
  String? userId;
  String portalRole = 'teacher';

  /// Gọi khi server báo token hết hạn (main.dart gắn hàm đưa về màn đăng nhập).
  void Function()? onSessionExpired;

  bool get isLoggedIn => _token != null && _token!.isNotEmpty;
  bool get canManageDispatch => portalRole == 'admin' || portalRole == 'student_affairs';

  void setToken(String? token, {String? userId, String? portalRole}) {
    _token = (token == null || token.isEmpty) ? null : token;
    if (userId != null && userId.isNotEmpty) {
      this.userId = userId;
    } else if (_token == null) {
      this.userId = null;
    }
    if (portalRole != null && portalRole.isNotEmpty) {
      this.portalRole = portalRole;
    } else if (_token == null) {
      this.portalRole = 'teacher';
    }
  }

  Map<String, String> headers({bool json = false}) => {
    if (json) 'Content-Type': 'application/json',
    if (isLoggedIn) 'Authorization': 'Token $_token',
  };

  /// Ném SessionExpiredException nếu server trả 401 (token không còn hợp lệ).
  void checkAuth(http.BaseResponse response) {
    if (response.statusCode == 401) {
      final wasLoggedIn = isLoggedIn;
      _token = null;
      if (wasLoggedIn) onSessionExpired?.call();
      throw const SessionExpiredException();
    }
  }

  /// Thu hồi token ở server (không chờ kết quả) và xóa token trong app.
  void logout() {
    final token = _token;
    _token = null;
    userId = null;
    portalRole = 'teacher';
    if (token == null) return;
    http
        .post(Uri.parse('${ApiEndpoints.baseUrl}/api/users/logout/'), headers: {'Authorization': 'Token $token'})
        .timeout(timeout)
        .catchError((_) => http.Response('', 0));
  }
}
