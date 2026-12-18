import 'package:flutter/material.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';
import 'general_settings_screen.dart';
import 'safety_utilities_screens.dart';

/// Màn hình Trang chủ mới theo bố cục tham khảo SOS An ninh trật tự, giữ nguyên
/// theme xanh dương - đỏ hiện tại của ứng dụng SOS Học đường.
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.userId,
    required this.userFullName,
    required this.userRole,
    required this.userDepartment,
    required this.onTapAvatar,
    required this.onCreateReport,
    required this.onOpenCounseling,
  });

  final String userId;
  final String userFullName;
  final String userRole;
  final String userDepartment;
  final VoidCallback onTapAvatar;
  final VoidCallback onCreateReport;
  final VoidCallback onOpenCounseling;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  AnnouncementCategory _selectedNewsCategory = AnnouncementCategory.all;
  List<AnnouncementItem> _newsItems = NewsFeedService.cachedOrFallback;
  bool _loadingNews = false;

  @override
  void initState() {
    super.initState();
    _loadNews();
  }

  Future<void> _loadNews({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loadingNews = true);
    final fresh = await NewsFeedService().fetchOfficialNews(
      forceRefresh: forceRefresh,
    );
    if (mounted) {
      setState(() {
        _newsItems = fresh;
        _loadingNews = false;
      });
    }
  }

  String _formattedToday(bool isEn) {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final yyyy = now.year.toString();
    const weekdaysVi = [
      'Thứ hai',
      'Thứ ba',
      'Thứ tư',
      'Thứ năm',
      'Thứ sáu',
      'Thứ bảy',
      'Chủ nhật',
    ];
    const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final weekday = isEn
        ? weekdaysEn[now.weekday - 1]
        : weekdaysVi[now.weekday - 1];
    return '$weekday, $dd/$mm/$yyyy';
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GeneralSettingsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppDashboardStrings(LanguageController.instance.locale);
    final isEn = strings.isEn;
    final filteredAnnouncements =
        _selectedNewsCategory == AnnouncementCategory.all
            ? _newsItems
            : _newsItems
                .where((a) => a.category == _selectedNewsCategory)
                .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadNews(forceRefresh: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(strings),
                const SizedBox(height: 12),
                _buildContextStrip(isEn),
                const SizedBox(height: 14),
                _buildCreateReportButton(strings),
                const SizedBox(height: 20),
                _buildUtilitiesSection(strings),
                const SizedBox(height: 22),
                _buildAnnouncementsSection(
                  strings,
                  isEn,
                  filteredAnnouncements,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Header theo yêu cầu: Avatar & tên bên trái, Cài đặt chung bên phải.
  Widget _buildHeader(AppDashboardStrings strings) {
    final initial = widget.userFullName.trim().isNotEmpty
        ? widget.userFullName.trim()[0].toUpperCase()
        : 'U';
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: widget.onTapAvatar,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF0B6EDB),
                        width: 1.8,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 21,
                      backgroundColor: const Color(0xFF0D4D8A),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.userFullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0A2F5D),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.userRole} · ${widget.userDepartment}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF53709F),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE1ECFF)),
          ),
          child: IconButton(
            tooltip: strings.settingsTitle,
            onPressed: _openSettings,
            icon: const Icon(
              Icons.settings_rounded,
              color: Color(0xFF0D4D8A),
              size: 22,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContextStrip(bool isEn) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.school_rounded,
            size: 16,
            color: Color(0xFF1565C0),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'ĐH Kinh tế - Luật (UEL)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0B3B78),
              ),
            ),
          ),
          Text(
            _formattedToday(isEn),
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateReportButton(AppDashboardStrings strings) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: widget.onCreateReport,
        icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
        label: Text(
          strings.createReportCta,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFC62828),
          foregroundColor: Colors.white,
          elevation: 1,
          shadowColor: const Color(0xFFC62828).withValues(alpha: 0.30),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildUtilitiesSection(AppDashboardStrings strings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          strings.utilitiesTitle,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0A2F5D),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE3ECFF)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _UtilityTile(
                  icon: Icons.support_agent_rounded,
                  label: strings.counselingUtility,
                  color: const Color(0xFF0B6EDB),
                  onTap: widget.onOpenCounseling,
                ),
              ),
              Expanded(
                child: _UtilityTile(
                  icon: Icons.location_on_rounded,
                  label: strings.safeZonesUtility,
                  color: const Color(0xFF1AA06A),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SafeZonesScreen(),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _UtilityTile(
                  icon: Icons.menu_book_rounded,
                  label: strings.handbookUtility,
                  color: const Color(0xFFD97706),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HandbookScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementsSection(
    AppDashboardStrings strings,
    bool isEn,
    List<AnnouncementItem> items,
  ) {
    final sectionCategories = _selectedNewsCategory == AnnouncementCategory.all
        ? const [
            AnnouncementCategory.schoolViolence,
            AnnouncementCategory.cyberSafety,
            AnnouncementCategory.counselingSkills,
            AnnouncementCategory.school,
          ]
        : [_selectedNewsCategory];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.schoolNewsTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0A2F5D),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AllAnnouncementsScreen(
                    initialCategory: _selectedNewsCategory,
                  ),
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC62828),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                strings.seeAll,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: AnnouncementCategory.values.map((cat) {
              final selected = _selectedNewsCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    SchoolAnnouncementsData.categoryLabel(cat, isEn: isEn),
                  ),
                  selected: selected,
                  selectedColor: const Color(0xFF0B6EDB),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF0A2F5D),
                  ),
                  side: BorderSide(
                    color: selected
                        ? const Color(0xFF0B6EDB)
                        : const Color(0xFFDCE7FA),
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedNewsCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (_loadingNews)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        ...sectionCategories.map((cat) {
          final sectionItems =
              items.where((a) => a.category == cat).toList();
          if (sectionItems.isEmpty) return const SizedBox.shrink();
          final maxItems =
              _selectedNewsCategory == AnnouncementCategory.all ? 2 : 6;
          final visible = sectionItems.take(maxItems).toList();

          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        SchoolAnnouncementsData.categoryLabel(cat, isEn: isEn),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AllAnnouncementsScreen(
                            initialCategory: cat,
                          ),
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFC62828),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        strings.seeAll,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...visible.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  return Column(
                    children: [
                      _VerticalNewsCard(
                        item: item,
                        onTap: () => openAnnouncementItem(context, item),
                      ),
                      if (idx < visible.length - 1)
                        const Divider(
                          height: 22,
                          color: Color(0xFFE2E8F0),
                        )
                      else
                        const SizedBox(height: 8),
                    ],
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _VerticalNewsCard extends StatelessWidget {
  const _VerticalNewsCard({
    required this.item,
    required this.onTap,
  });

  final AnnouncementItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnnouncementThumbnail(
              item: item,
              width: double.infinity,
              height: 172,
              borderRadius: 12,
            ),
            const SizedBox(height: 10),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A2F5D),
                height: 1.32,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(item.icon, size: 13, color: item.accentColor),
                const SizedBox(width: 4),
                Text(
                  item.badgeLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: item.accentColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '· ${item.publishedDate}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                  ),
                ),
                const Spacer(),
                if (item.sourceName != null) ...[
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 12,
                    color: Color(0xFF1565C0),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      item.sourceName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1565C0),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UtilityTile extends StatelessWidget {
  const _UtilityTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.10),
                border: Border.all(
                  color: color.withValues(alpha: 0.28),
                  width: 1.5,
                ),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0A2F5D),
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
