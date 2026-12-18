import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_session.dart';
import '../domain/auth_models.dart';
import '../domain/auth_service.dart';

class GoogleOAuthConfig {
  const GoogleOAuthConfig({required this.enabled, required this.clientId});
  final bool enabled;
  final String clientId;
}

class DjangoAuthService implements AuthService {
  DjangoAuthService({String? baseUrl, http.Client? httpClient})
      : baseUrl = baseUrl ?? '${ApiEndpoints.baseUrl}/api/users',
        _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _httpClient;
  static Future<void>? _googleInitFuture;

  AuthSession _parseSessionResponse(
    http.Response response, {
    String fallbackEmail = '',
    AuthErrorKind failureKind = AuthErrorKind.invalidCredentials,
    String defaultError = 'Login failed',
  }) {
    final data = _tryDecode(response.body);
    if (response.statusCode == 200) {
      final uid = data['userId']?.toString() ?? '1';
      final portalRole =
          (data['portalRole'] ?? data['role'] ?? 'student').toString().toLowerCase();
      final token = (data['accessToken'] ?? data['token']) as String?;
      ApiSession.instance.setToken(
        token,
        userId: uid,
        portalRole: portalRole,
      );
      return AuthSession(
        userId: uid,
        fullName: data['fullName'] as String? ?? 'User',
        email: data['email'] as String? ?? fallbackEmail,
        role: switch (portalRole) {
          'admin' => AuthRole.admin,
          'teacher' || 'counselor' || 'student_affairs' => AuthRole.teacher,
          _ => switch (data['role']) {
              'admin' => AuthRole.admin,
              'teacher' => AuthRole.teacher,
              _ => (data['isAdmin'] == true ? AuthRole.admin : AuthRole.student),
            },
        },
        portalRole: portalRole,
        roleLabel: (data['roleLabel'] ?? '').toString(),
        department: data['department'] as String?,
        assignedClass: (data['assignedClass'] ??
            data['studentClass'] ??
            data['className']) as String?,
        accessToken: token,
      );
    }

    final errorMsg = data['error'] as String? ?? defaultError;
    throw AuthException(failureKind, message: errorMsg);
  }

  Map<String, dynamic> _tryDecode(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Lấy Google OAuth Client ID từ `--dart-define` hoặc từ `/api/users/google/config/`.
  Future<GoogleOAuthConfig> fetchGoogleOAuthConfig() async {
    final localClientId = ApiEndpoints.resolveGoogleOAuthClientId();
    if (localClientId.isNotEmpty) {
      return GoogleOAuthConfig(enabled: true, clientId: localClientId);
    }
    try {
      final response = await _httpClient
          .get(Uri.parse('$baseUrl/google/config/'))
          .timeout(const Duration(seconds: 6));
      final data = _tryDecode(response.body);
      final clientId = (data['clientId'] as String? ?? '').trim();
      final enabled = data['enabled'] as bool? ?? clientId.isNotEmpty;
      return GoogleOAuthConfig(
        enabled: enabled && clientId.isNotEmpty,
        clientId: clientId,
      );
    } catch (_) {
      return const GoogleOAuthConfig(enabled: false, clientId: '');
    }
  }

  Future<void> initializeGoogleSignIn(String clientId) async {
    if (clientId.trim().isEmpty) return;
    _googleInitFuture ??= GoogleSignIn.instance.initialize(
      clientId: kIsWeb ? clientId : null,
      serverClientId: kIsWeb ? null : clientId,
    );
    try {
      await _googleInitFuture;
    } catch (_) {
      _googleInitFuture = null;
      rethrow;
    }
  }

  /// Hoàn tất đăng nhập Google sau khi nhận được [GoogleSignInAccount] (dùng cho nút Web GIS & Mobile).
  Future<AuthSession> completeGoogleSignIn(
    GoogleSignInAccount account,
    AuthRole role,
  ) async {
    try {
      final idToken = account.authentication.idToken;
      String? accessToken;
      if (idToken == null || idToken.isEmpty) {
        final authorization = await account.authorizationClient
            .authorizationForScopes(const ['email', 'profile']);
        accessToken = authorization?.accessToken;
      }

      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        throw const AuthException(
          AuthErrorKind.configuration,
          message:
              'Không nhận được Google token. Kiểm tra lại Web Client ID (GOOGLE_OAUTH_CLIENT_ID) trên Google Cloud Console.',
        );
      }

      final response = await _httpClient
          .post(
            Uri.parse('$baseUrl/google/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'idToken': idToken ?? '',
              'accessToken': accessToken ?? '',
              'role': role.name,
              if ((account.displayName ?? '').trim().isNotEmpty)
                'fullName': account.displayName!.trim(),
            }),
          )
          .timeout(ApiSession.timeout);

      return _parseSessionResponse(
        response,
        fallbackEmail: account.email,
        failureKind: AuthErrorKind.provider,
        defaultError: 'Google sign in failed',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(AuthErrorKind.network, message: e.toString());
    }
  }

  @override
  Future<AuthSession> login(LoginRequest request) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('$baseUrl/login/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': request.email,
              'password': request.password,
              'role': request.role.name,
            }),
          )
          .timeout(ApiSession.timeout);

      return _parseSessionResponse(response, fallbackEmail: request.email);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(AuthErrorKind.network, message: e.toString());
    }
  }

  @override
  Future<RegistrationResult> register(RegisterRequest request) async {
    try {
      final response = await _httpClient
          .post(
            Uri.parse('$baseUrl/register/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'fullName': request.fullName,
              'email': request.email,
              'password': request.password,
              'role': request.role.name,
            }),
          )
          .timeout(ApiSession.timeout);

      final data = _tryDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return RegistrationResult(
          userId: data['userId'] as String? ?? '1',
          requiresEmailVerification: false,
        );
      }
      final errorMsg = data['error'] as String? ?? 'Registration failed';
      throw AuthException(AuthErrorKind.validation, message: errorMsg);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(AuthErrorKind.network, message: e.toString());
    }
  }

  @override
  Future<void> requestPasswordReset({
    required String email,
    required AppLocale locale,
  }) async {
    // Backend chưa mở endpoint reset password; giữ thông báo hướng dẫn cho người dùng.
    throw AuthException(
      AuthErrorKind.configuration,
      message: locale == AppLocale.vi
          ? 'Vui lòng liên hệ Phòng Công tác Sinh viên hoặc đăng nhập bằng tài khoản Google trường.'
          : 'Please contact Student Affairs or sign in with your university Google account.',
    );
  }

  @override
  Future<void> resetPassword(ResetPasswordRequest request) async {
    throw const AuthException(
      AuthErrorKind.configuration,
      message: 'Tính năng đặt lại mật khẩu cần thực hiện qua quản trị viên hệ thống.',
    );
  }

  @override
  Future<AuthSession> signInWithGoogle(AuthRole role) async {
    try {
      final config = await fetchGoogleOAuthConfig();
      if (!config.enabled || config.clientId.isEmpty) {
        throw const AuthException(
          AuthErrorKind.configuration,
          message:
              'Google OAuth chưa được cấu hình. Hãy điền GOOGLE_OAUTH_CLIENT_ID vào file .env trên server.',
        );
      }

      await initializeGoogleSignIn(config.clientId);
      GoogleSignInAccount? account;
      if (GoogleSignIn.instance.supportsAuthenticate()) {
        account = await GoogleSignIn.instance.authenticate(
          scopeHint: const ['email', 'profile', 'openid'],
        );
      } else {
        final attempt = GoogleSignIn.instance.attemptLightweightAuthentication(
          reportAllExceptions: true,
        );
        if (attempt != null) {
          account = await attempt;
        }
      }

      if (account == null) {
        throw const AuthException(
          AuthErrorKind.provider,
          message: 'Hãy bấm vào nút "Tiếp tục với Google" bên dưới để chọn tài khoản.',
        );
      }

      return completeGoogleSignIn(account, role);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(
        AuthErrorKind.network,
        message: 'Lỗi đăng nhập Google: $e',
      );
    }
  }

  @override
  Future<AuthSession> signInWithApple(AuthRole role) async {
    throw const AuthException(
      AuthErrorKind.provider,
      message: 'Apple sign in not supported',
    );
  }
}
