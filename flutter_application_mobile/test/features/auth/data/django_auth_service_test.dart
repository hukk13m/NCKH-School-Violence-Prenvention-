import 'dart:convert';

import 'package:flutter_application_mobile/features/auth/data/django_auth_service.dart';
import 'package:flutter_application_mobile/features/auth/domain/auth_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'signInWithGoogle fetches backend config, exchanges Google token, and builds session',
    () async {
      String? fetchedClientId;
      Map<String, dynamic>? postedBody;

      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/google/config/')) {
          return http.Response(
            jsonEncode({
              'enabled': true,
              'clientId': 'web-client-123.apps.googleusercontent.com',
            }),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith('/google/')) {
          postedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'status': 'success',
              'userId': '42',
              'fullName': 'Co Tu Van',
              'email': 'tuvan@uel.edu.vn',
              'role': 'teacher',
              'accessToken': 'token_42',
              'refreshToken': 'refresh_42',
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final service = DjangoAuthService(
        baseUrl: 'http://127.0.0.1:8000/api/users',
        httpClient: client,
        googleTokenFetcher: (clientId) async {
          fetchedClientId = clientId;
          return const GoogleOAuthTokens(
            idToken: 'google-id-token-abc',
            fullName: 'Co Tu Van',
          );
        },
      );

      final session = await service.signInWithGoogle(AuthRole.teacher);
      expect(fetchedClientId, 'web-client-123.apps.googleusercontent.com');
      expect(postedBody?['idToken'], 'google-id-token-abc');
      expect(postedBody?['role'], 'teacher');
      expect(session.userId, '42');
      expect(session.email, 'tuvan@uel.edu.vn');
      expect(session.role, AuthRole.teacher);
      expect(session.accessToken, 'token_42');
    },
  );

  test(
    'signInWithGoogle throws configuration AuthException when server key is missing',
    () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'enabled': false, 'clientId': ''}),
          200,
        );
      });

      final service = DjangoAuthService(
        baseUrl: 'http://127.0.0.1:8000/api/users',
        httpClient: client,
        googleTokenFetcher: (_) async =>
            const GoogleOAuthTokens(idToken: 'unused'),
      );

      expect(
        () => service.signInWithGoogle(AuthRole.student),
        throwsA(
          isA<AuthException>().having(
            (e) => e.kind,
            'kind',
            AuthErrorKind.configuration,
          ),
        ),
      );
    },
  );
}
