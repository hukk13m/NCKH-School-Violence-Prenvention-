import 'package:flutter/material.dart';

import '../../../core/localization/app_language.dart';
import '../../../core/network/api_session.dart';
import '../../../core/theme/portal_theme.dart';
import '../data/portal_news_data.dart';
import 'widgets/floating_sos_button.dart';
import 'widgets/portal_footer.dart';
import 'widgets/portal_header.dart';
import 'widgets/portal_home_content.dart';
import 'widgets/portal_inline_pages.dart';

/// Trang chủ công khai theo bố cục Cổng 1022 — toàn bộ luồng (Trang chủ, Giới thiệu,
/// Gửi tin báo, Tra cứu, SOS, Tư vấn, Điểm an toàn, Cẩm nang, Đọc báo) hiển thị NỘI TUYẾN,
/// KHÔNG dùng pop-up.
class PortalHomeScreen extends StatefulWidget {
  const PortalHomeScreen({super.key});

  @override
  State<PortalHomeScreen> createState() => _PortalHomeScreenState();
}

class _PortalHomeScreenState extends State<PortalHomeScreen> {
  final ScrollController _scrollCtrl = ScrollController();

  /// Các trang nội tuyến:
  /// 'home' | 'about' | 'report' | 'old_reports' | 'sos' | 'counseling' | 'safe_zones' | 'handbook' | 'article'
  String _activeView = 'home';
  String _trackInitialCode = '';
  PortalNewsItem? _activeArticle;

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.localeNotifier.addListener(_onLangChanged);
  }

  @override
  void dispose() {
    AppLanguage.instance.localeNotifier.removeListener(_onLangChanged);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onLangChanged() {
    if (mounted) setState(() {});
  }

  void _switchView(String view, {String trackCode = '', PortalNewsItem? article}) {
    setState(() {
      _activeView = view;
      if (trackCode.isNotEmpty) _trackInitialCode = trackCode;
      if (article != null) _activeArticle = article;
    });
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  void _goToLogin() {
    Navigator.of(context).pushNamed('/auth');
  }

  void _goToRegister() {
    Navigator.of(context).pushNamed('/register');
  }

  void _goToWorkspace() {
    final role = ApiSession.instance.portalRole;
    if (role == 'admin') {
      Navigator.of(context).pushReplacementNamed('/admin/dashboard');
    } else if (role == 'student') {
      Navigator.of(context).pushReplacementNamed('/student/home');
    } else {
      Navigator.of(context).pushReplacementNamed('/teacher/dashboard');
    }
  }

  String get _headerActiveNav {
    return switch (_activeView) {
      'about' => 'about',
      'report' => 'report',
      'old_reports' => 'old_reports',
      'counseling' || 'safe_zones' || 'handbook' || 'sos' => 'support',
      _ => 'home',
    };
  }

  Widget _buildActivePageBody() {
    switch (_activeView) {
      case 'report':
        return PortalSubmitReportPage(
          onBackHome: () => _switchView('home'),
          onOpenTrackWithCode: (code) =>
              _switchView('old_reports', trackCode: code),
        );
      case 'old_reports':
        return PortalTrackCasePage(
          initialCode: _trackInitialCode,
          onBackHome: () => _switchView('home'),
          onGoWorkspace: ApiSession.instance.isLoggedIn ? _goToWorkspace : null,
        );
      case 'about':
        return PortalAboutPage(
          onBackHome: () => _switchView('home'),
          onTapReport: () => _switchView('report'),
          onTapSos: () => _switchView('sos'),
          onTapTrack: () => _switchView('old_reports'),
        );
      case 'sos':
        return PortalSosPage(
          onBackHome: () => _switchView('home'),
          onOpenTrackWithCode: (code) =>
              _switchView('old_reports', trackCode: code),
        );
      case 'counseling':
        return PortalCounselingPage(
          onBackHome: () => _switchView('home'),
        );
      case 'safe_zones':
        return PortalSafeZonesPage(
          onBackHome: () => _switchView('home'),
        );
      case 'handbook':
        return PortalHandbookPage(
          onBackHome: () => _switchView('home'),
          onTapReport: () => _switchView('report'),
        );
      case 'article':
        if (_activeArticle != null) {
          return PortalArticleDetailPage(
            item: _activeArticle!,
            onBack: () => _switchView('home'),
            onTapReport: () => _switchView('report'),
          );
        }
        return _buildHomeFeed();
      default:
        return _buildHomeFeed();
    }
  }

  Widget _buildHomeFeed() {
    return PortalHomeContent(
      onTapCreateReport: () => _switchView('report'),
      onTapSos: () => _switchView('sos'),
      onTapTrackCode: (code) => _switchView('old_reports', trackCode: code),
      onTapCounseling: () => _switchView('counseling'),
      onTapSafeZones: () => _switchView('safe_zones'),
      onTapHandbook: () => _switchView('handbook'),
      onTapArticle: (item) => _switchView('article', article: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 720;
    final loggedIn = ApiSession.instance.isLoggedIn;

    return Scaffold(
      backgroundColor: PortalColors.canvas,
      floatingActionButton: FloatingSosButton(
        onPressed: () => _switchView('sos'),
      ),
      body: Column(
        children: [
          PortalHeader(
            isLoggedIn: loggedIn,
            userFullName: loggedIn ? (isVi ? 'Đã đăng nhập' : 'Signed In') : '',
            userRoleLabel: loggedIn ? ApiSession.instance.portalRole : '',
            unreadNotifications: 0,
            activeNav: _headerActiveNav,
            onTapHome: () => _switchView('home'),
            onTapAbout: () => _switchView('about'),
            onTapReport: () => _switchView('report'),
            onTapOldReports: () {
              if (loggedIn) {
                _goToWorkspace();
              } else {
                _switchView('old_reports');
              }
            },
            onTapCounseling: () => _switchView('counseling'),
            onTapSafeZones: () => _switchView('safe_zones'),
            onTapHandbook: () => _switchView('handbook'),
            onTapSos: () => _switchView('sos'),
            onTapNotifications: () {
              if (loggedIn) {
                _goToWorkspace();
              } else {
                _switchView('old_reports');
              }
            },
            onTapLogin: _goToLogin,
            onTapRegister: _goToRegister,
            onTapAccount: _goToWorkspace,
            onTapLogout: () {
              ApiSession.instance.logout();
              setState(() {});
            },
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                controller: _scrollCtrl,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: width >= 1280
                              ? 64
                              : width >= 768
                                  ? 36
                                  : 16,
                          vertical: isMobile ? 20 : 32,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1400),
                            child: _buildActivePageBody(),
                          ),
                        ),
                      ),
                      const PortalFooter(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
