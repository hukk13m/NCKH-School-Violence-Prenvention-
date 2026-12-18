import '../domain/auth_service.dart';
import 'django_auth_service.dart';

class AuthServiceFactory {
  const AuthServiceFactory({String? mode})
      : mode = mode ??
            const String.fromEnvironment(
              'AUTH_MODE',
              defaultValue: 'django',
            );

  final String mode;

  AuthService create() {
    return DjangoAuthService();
  }
}

