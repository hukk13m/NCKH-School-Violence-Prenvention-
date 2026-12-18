import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../domain/auth_models.dart';
import '../domain/auth_service.dart';

String _getDefaultAuthBaseUrl() => '${resolveApiBaseUrl()}/api/users';

class GoogleOAuthTokens {
  const GoogleOAuthTokens({
    this.idToken,
    this.accessToken,
    this.fullName,
  });

  final String? idToken;
  final String? accessToken;
  final String? fullName;
}

typedef GoogleOAuthTokenFetcher = Future<GoogleOAuthTokens> Function(
  String clientId,
);

class DjangoAuthService implements AuthService {
  DjangoAuthService({
    String? baseUrl,
    http.Client? httpClient,
    GoogleOAuthTokenFetcher? googleTokenFetcher,
  }) : baseUrl = baseUrl ?? _getDefaultAuthBaseUrl(),
       _httpClient = httpClient ?? http.Client(),
       _googleTokenFetcher = googleTokenFetcher ?? _defaultGoogleTokenFetcher;

  final String baseUrl;
  final http.Client _httpClient;
  final GoogleOAuthTokenFetcher _googleTokenFetcher;

  static Future<void>? _googleInitFuture;

  List<String> _endpointUrls(String endpoint) {
    return baseUrl == _getDefaultAuthBaseUrl()
        ? apiUrlCandidates('/api/users/$endpoint')
        : <String>['$baseUrl/$endpoint'];
  }

  Future<http.Response> _requestJson(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(milliseconds: 2500),
  }) async {
    final urls = _endpointUrls(endpoint);
    Object? lastErr;
    for (final url in urls) {
      try {
        final uri = Uri.parse(url);
        if (method == 'GET') {
          return await _httpClient.get(uri).timeout(timeout);
        }
        return await _httpClient
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode(body ?? const <String, dynamic>{}),
            )
            .timeout(timeout);
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr ?? Exception('Không thể kết nối tới Backend Server');
  }

  AuthSession _parseSessionResponse(
    http.Response response, {
    String fallbackEmail = '',
    AuthErrorKind failureKind = AuthErrorKind.invalidCredentials,
    String defaultError = 'Login failed',
  }) {
    final data = _tryDecodeMap(response.body);
    if (response.statusCode == 200) {
      return AuthSession(
        userId: data['userId'] as String? ?? '1',
        fullName: data['fullName'] as String? ?? 'User',
        email: data['email'] as String? ?? fallbackEmail,
        role: (data['role'] == 'teacher')
            ? AuthRole.teacher
            : AuthRole.student,
        accessToken: data['accessToken'] as String?,
        refreshToken: data['refreshToken'] as String?,
      );
    }

    final errorMsg = data['error'] as String? ?? defaultError;
    final resolvedKind = response.statusCode == 503
        ? AuthErrorKind.configuration
        : failureKind;
    throw AuthException(resolvedKind, message: errorMsg);
  }

  Map<String, dynamic> _tryDecodeMap(String rawBody) {
    if (rawBody.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(rawBody);
      return decoded is Map<String, dynamic> ? decoded : const <String, dynamic>{};
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  Future<String> _resolveGoogleClientId() async {
    final localClientId = resolveGoogleOAuthClientId();
    if (localClientId.isNotEmpty) {
      return localClientId;
    }

    final configResponse = await _requestJson(
      'GET',
      'google/config/',
      timeout: const Duration(seconds: 5),
    );
    final config = _tryDecodeMap(configResponse.body);
    final serverClientId = (config['clientId'] as String? ?? '').trim();
    final enabled = config['enabled'] as bool? ?? serverClientId.isNotEmpty;

    if (!enabled || serverClientId.isEmpty) {
      throw const AuthException(
        AuthErrorKind.configuration,
        message:
            'Google OAuth chưa được cấu hình. Hãy điền GOOGLE_OAUTH_CLIENT_ID vào file .env trên server.',
      );
    }
    return serverClientId;
  }

  static Future<GoogleOAuthTokens> _defaultGoogleTokenFetcher(
    String clientId,
  ) async {
    try {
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
          message: 'Thiết bị hoặc trình duyệt chưa hỗ trợ luồng đăng nhập Google trực tiếp.',
        );
      }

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
              'Không nhận được Google token. Kiểm tra lại Web Client ID (GOOGLE_OAUTH_CLIENT_ID) và SHA-1 Android trên Google Cloud Console.',
        );
      }

      return GoogleOAuthTokens(
        idToken: idToken,
        accessToken: accessToken,
        fullName: account.displayName,
      );
    } on AuthException {
      rethrow;
    } on GoogleSignInException catch (e) {
      final desc = (e.description ?? '').trim();
      final lowerDesc = desc.toLowerCase();
      final looksLikeReauthOrConfig = lowerDesc.contains('reauth') ||
          lowerDesc.contains('16') ||
          lowerDesc.contains('10') ||
          lowerDesc.contains('developer') ||
          lowerDesc.contains('config') ||
          lowerDesc.contains('mismatch') ||
          lowerDesc.contains('unauthorized');

      if (e.code == GoogleSignInExceptionCode.canceled &&
          !looksLikeReauthOrConfig) {
        final detail = desc.isEmpty ? '' : ' ($desc)';
        throw AuthException(
          AuthErrorKind.provider,
          message:
              'Bạn đã hủy đăng nhập Google$detail. Nếu bạn đã chọn tài khoản nhưng vẫn bị thoát, hãy kiểm tra Android OAuth Client (Package: com.uel.svps + SHA-1) và Web Client ID trên Google Cloud Console.',
        );
      }
      if (e.code == GoogleSignInExceptionCode.interrupted) {
        throw AuthException(
          AuthErrorKind.provider,
          message:
              'Quá trình đăng nhập Google bị gián đoạn${desc.isEmpty ? '' : ' ($desc)'}. Vui lòng thử lại.',
        );
      }
      if (looksLikeReauthOrConfig ||
          e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw AuthException(
          AuthErrorKind.configuration,
          message:
              'Lỗi cấu hình Google OAuth (${desc.isEmpty ? e.code.name : desc}). Kiểm tra Package Name (com.uel.svps), SHA-1 và Web Client ID trên Google Cloud Console.',
        );
      }
      throw AuthException(
        AuthErrorKind.provider,
        message: 'Đăng nhập Google thất bại: ${desc.isEmpty ? e.code.name : desc}',
      );
    }
  }

  @override
  Future<AuthSession> login(LoginRequest request) async {
    try {
      final response = await _requestJson(
        'POST',
        'login/',
        body: {
          'email': request.email,
          'password': request.password,
          'role': request.role.name,
        },
      );
      return _parseSessionResponse(response, fallbackEmail: request.email);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(
        AuthErrorKind.network,
        message:
            'Lỗi kết nối Server ($e). Đang gọi $baseUrl. Kiểm tra Django đã chạy và địa chỉ API_BASE có đúng không.',
      );
    }
  }

  @override
  Future<RegistrationResult> register(RegisterRequest request) async {
    try {
      final response = await _requestJson(
        'POST',
        'register/',
        body: {
          'fullName': request.fullName,
          'email': request.email,
          'password': request.password,
          'role': request.role.name,
        },
      );

      final data = _tryDecodeMap(response.body);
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
  }) async {}

  @override
  Future<void> resetPassword(ResetPasswordRequest request) async {}

  @override
  Future<AuthSession> signInWithGoogle(AuthRole role) async {
    try {
      final clientId = await _resolveGoogleClientId();
      final tokens = await _googleTokenFetcher(clientId);
      final response = await _requestJson(
        'POST',
        'google/',
        timeout: const Duration(seconds: 10),
        body: {
          'idToken': tokens.idToken ?? '',
          'accessToken': tokens.accessToken ?? '',
          'role': role.name,
          if (tokens.fullName != null && tokens.fullName!.isNotEmpty)
            'fullName': tokens.fullName,
        },
      );

      return _parseSessionResponse(
        response,
        failureKind: AuthErrorKind.provider,
        defaultError: 'Google sign in failed',
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(
        AuthErrorKind.network,
        message:
            'Lỗi kết nối Server khi đăng nhập Google ($e). Kiểm tra Django đã chạy tại $baseUrl chưa.',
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
