import 'package:flutter/material.dart';

import 'core/network/api_session.dart';
import 'core/theme/portal_theme.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/dashboard/presentation/teacher_dashboard_screen.dart';
import 'features/portal/presentation/portal_home_screen.dart';

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

void main() {
  // Token hết hạn / bị thu hồi -> báo và quay về màn đăng nhập
  ApiSession.instance.onSessionExpired = () {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(
      const SnackBar(
        content: Text('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.'),
      ),
    );
    nav.pushNamedAndRemoveUntil('/auth', (_) => false);
  };
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'SVPS · Cổng An Toàn Học Đường UEL',
        debugShowCheckedModeBanner: false,
        theme: PortalTheme.buildThemeData(),
        initialRoute: '/',
        routes: {
          '/': (_) => const PortalHomeScreen(),
          '/auth': (_) => const AuthScreen(),
          '/register': (_) => const AuthScreen(initialMode: AuthFormMode.register),
          '/student/home': (_) => const DashboardScreen(),
          '/teacher/dashboard': (_) => const TeacherDashboardScreen(),
          '/admin/dashboard': (_) => const TeacherDashboardScreen(isAdmin: true),
        },
      );
}
