import 'package:flutter/material.dart';

import 'core/network/api_session.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/dashboard/presentation/teacher_dashboard_screen.dart';

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

void main() {
  // Token hết hạn / bị thu hồi -> báo và quay về màn đăng nhập
  ApiSession.instance.onSessionExpired = () {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    ScaffoldMessenger.maybeOf(nav.context)?.showSnackBar(
      const SnackBar(content: Text('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.')),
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
    title: 'School Violation Detector',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF033877),
        primary: const Color(0xFF033877),
        secondary: const Color(0xFFE85D26),
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: const Color(0xFFF5F7FA),
      inputDecorationTheme: const InputDecorationTheme(isDense: true),
    ),
    home: const AuthScreen(),
    routes: {
      '/auth': (_) => const AuthScreen(),
      '/student/home': (_) => const DashboardScreen(),
      '/teacher/dashboard': (_) => const TeacherDashboardScreen(),
      '/admin/dashboard': (_) => const TeacherDashboardScreen(isAdmin: true),
    },
  );
}
