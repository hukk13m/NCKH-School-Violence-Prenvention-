import 'dart:async';

import 'package:flutter/material.dart';

import 'features/auth/presentation/auth_screen.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/sos/data/sos_user_store.dart';
import 'features/sos/presentation/sos_entry_screen.dart';
import 'features/sos/presentation/sos_screen.dart';
import 'features/sos/services/cadebot_voice_service.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'School Violation Detector',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'OpenSans',
          colorScheme:
              ColorScheme.fromSeed(seedColor: const Color(0xff0b3b7a)),
          inputDecorationTheme: const InputDecorationTheme(isDense: true),
        ),
        home: const _SosTriggerBootstrap(child: AuthScreen()),
        routes: {
          '/auth': (_) => const _SosTriggerBootstrap(child: AuthScreen()),
          '/student/home': (_) =>
              const _SosTriggerBootstrap(child: DashboardScreen()),
          '/teacher/dashboard': (_) =>
              const _SosTriggerBootstrap(child: DashboardScreen()),
        },
      );
}

/// Lắng nghe trigger SOS từ nền (CadeBot) ở mức toàn cục và mở màn hình SOS
/// với đếm ngược 5 giây, kể cả khi app đang ở màn khác hoặc vừa được mở lại.
class _SosTriggerBootstrap extends StatefulWidget {
  const _SosTriggerBootstrap({required this.child});

  final Widget child;

  @override
  State<_SosTriggerBootstrap> createState() => _SosTriggerBootstrapState();
}

class _SosTriggerBootstrapState extends State<_SosTriggerBootstrap>
    with WidgetsBindingObserver {
  StreamSubscription<String>? _sub;
  bool _opening = false;
  DateTime? _lastOpenedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = CadeBotVoiceService().onSosTriggered.listen((reason) {
      _openSos(autoCountdown: true, reason: reason);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePending());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _consumePending();
    }
  }

  Future<void> _consumePending() async {
    final pending = await CadeBotVoiceService().consumePendingSosTrigger();
    if (pending == null) return;
    await _openSos(
      autoCountdown: pending.autoCountdown,
      reason: pending.reason,
    );
  }

  Future<void> _openSos({
    required bool autoCountdown,
    required String reason,
  }) async {
    if (SosScreen.isActiveScreen) return;
    final now = DateTime.now();
    if (_opening) return;
    if (_lastOpenedAt != null &&
        now.difference(_lastOpenedAt!) < const Duration(seconds: 6)) {
      return;
    }
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    _opening = true;
    _lastOpenedAt = now;
    try {
      final user = await SosUserStore().load();
      final userId = user?.userId ?? '';
      final userName = user?.userName ?? 'Người dùng';
      await nav.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'sos_emergency'),
          builder: (_) => SosEntryScreen(
            userId: userId,
            userName: userName,
            autoStartCountdown: autoCountdown,
            triggerReason: reason,
          ),
        ),
      );
    } catch (e) {
      debugPrint('SosTriggerBootstrap open error: $e');
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
