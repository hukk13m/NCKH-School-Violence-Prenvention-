// lib/features/dashboard/presentation/dashboard_screen.dart
import 'package:flutter/material.dart';
import '../../auth/domain/auth_models.dart';
import '../../report/presentation/report_panel.dart';
import '../../report/presentation/sos_panel.dart';
import '../../report/presentation/history_panel.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  int _historyRefreshTrigger = 0;

  String _userIdCode = '';
  String _userFullName = '';
  bool _initializedArgs = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedArgs) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is AuthSession) {
        _userIdCode = args.userId;
        _userFullName = args.fullName;
      }
      _initializedArgs = true;
    }
  }

  void _onActionSuccess() {
    // Đẩy trigger để HistoryPanel tự load lại
    setState(() => _historyRefreshTrigger++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('UEL Support Center - $_userFullName')),
      body: Row(
        children: [
          // Sidebar Menu
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => setState(() => _selectedIndex = i),
            labelType: NavigationRailLabelType.all,
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.report_problem), label: Text('Báo cáo')),
              NavigationRailDestination(icon: Icon(Icons.sos), label: Text('SOS')),
              NavigationRailDestination(icon: Icon(Icons.history), label: Text('Lịch sử')),
            ],
          ),
          const VerticalDivider(thickness: 1, width: 1),

          // Nội dung thay đổi theo Tab được chọn
          Expanded(
            child: switch (_selectedIndex) {
              0 => ReportPanel(userId: _userIdCode, onReportSuccess: _onActionSuccess),
              1 => SosPanel(userId: _userIdCode, onSosSuccess: _onActionSuccess),
              2 => HistoryPanel(userId: _userIdCode, refreshTrigger: _historyRefreshTrigger),
              _ => const SizedBox(),
            },
          ),
        ],
      ),
    );
  }
}