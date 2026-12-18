import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/theme/portal_theme.dart';
import '../../data/portal_news_data.dart';
import 'portal_inline_pages.dart';

/// Nội dung Trang chủ kết hợp format 1022 (cổng 3000) và dữ liệu/tiện ích từ Mobile SVPS:
/// - 6 ảnh banner trong `assets/images/banners/` tự động cross-fade mượt mà mỗi 5 giây.
/// - Thanh lọc có ô nhập từ khóa tìm kiếm trực tiếp từ Báo Mới + ngày + lĩnh vực.
/// - Mỗi khung chuyên mục hiển thị 3 báo với hiệu ứng trượt & mờ mượt khi bấm `<` `>`.
/// - Cột phải: nút "GỬI TIN BÁO" -> "TRA CỨU TIN BÁO ẨN DANH" -> "TIỆN ÍCH AN TOÀN HỌC ĐƯỜNG".
class PortalHomeContent extends StatefulWidget {
  const PortalHomeContent({
    super.key,
    required this.onTapCreateReport,
    required this.onTapSos,
    required this.onTapTrackCode,
    required this.onTapCounseling,
    this.onTapSafeZones,
    this.onTapHandbook,
    this.onTapArticle,
    this.searchQuery = '',
    this.externalUtilityIndex,
  });

  final VoidCallback onTapCreateReport;
  final VoidCallback onTapSos;
  final ValueChanged<String> onTapTrackCode;
  final VoidCallback onTapCounseling;
  final VoidCallback? onTapSafeZones;
  final VoidCallback? onTapHandbook;
  final ValueChanged<PortalNewsItem>? onTapArticle;
  final String searchQuery;
  final int? externalUtilityIndex;

  @override
  State<PortalHomeContent> createState() => _PortalHomeContentState();
}

class _PortalHomeContentState extends State<PortalHomeContent> {
  static const List<String> _bannerAssets = [
    'assets/images/banners/toa-a-moi.jpg',
    'assets/images/banners/artboard-6.jpg',
    'assets/images/banners/a1.jpg',
    'assets/images/banners/a2.jpg',
    'assets/images/banners/1-1.jpg',
    'assets/images/banners/09.jpg',
  ];

  final TextEditingController _keywordCtrl = TextEditingController();
  final TextEditingController _fromDateCtrl =
      TextEditingController(text: '1/1/2026');
  final TextEditingController _toDateCtrl =
      TextEditingController(text: '18/12/2026');
  final TextEditingController _inlineAnonCtrl = TextEditingController();

  int _currentSlide = 0;
  Timer? _autoSlideTimer;

  PortalNewsCategory _selectedCategory = PortalNewsCategory.all;
  PortalNewsCategory _appliedCategory = PortalNewsCategory.all;
  String _appliedKeyword = '';
  String _appliedFromDate = '1/1/2026';
  String _appliedToDate = '18/12/2026';
  bool _mobileFilterOpen = false;

  PortalNewsItem? _inlineSelectedArticle;
  String? _inlineSubPage; // 'safe_zones' | 'handbook'

  List<PortalNewsItem> _newsItems = PortalNewsRepository.cachedOrFallback;
  List<PortalNewsItem>? _liveSearchResults;
  bool _loadingNews = false;
  bool _searchingKeyword = false;

  // Lưu vị trí & hướng trượt (-1 = lùi, +1 = tiến) cho từng carousel để animate mượt
  final Map<String, int> _carouselOffsets = {};
  final Map<String, int> _carouselDirections = {};

  static const List<PortalNewsCategory> _orderedCategories = [
    PortalNewsCategory.schoolViolence,
    PortalNewsCategory.cyberSafety,
    PortalNewsCategory.counselingSkills,
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveNews();
    _startBannerTimer();
  }

  void _startBannerTimer() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      setState(() {
        _currentSlide = (_currentSlide + 1) % _bannerAssets.length;
      });
    });
  }

  Future<void> _loadLiveNews({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loadingNews = true);
    final fresh =
        await PortalNewsRepository.fetchLiveNews(forceRefresh: forceRefresh);
    if (mounted) {
      setState(() {
        _newsItems = fresh;
        _loadingNews = false;
      });
    }
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _keywordCtrl.dispose();
    _fromDateCtrl.dispose();
    _toDateCtrl.dispose();
    _inlineAnonCtrl.dispose();
    super.dispose();
  }

  void _goToSlide(int index) {
    final len = _bannerAssets.length;
    setState(() {
      _currentSlide = (index + len) % len;
    });
    // Reset bộ đếm 5s để banner vừa chọn không bị chuyển ngay lập tức
    _startBannerTimer();
  }

  void _openArticle(PortalNewsItem item) {
    if (widget.onTapArticle != null) {
      widget.onTapArticle!(item);
      return;
    }
    setState(() {
      _inlineSelectedArticle = item;
      _inlineSubPage = null;
    });
  }

  Future<void> _applyFilter() async {
    final kw = _keywordCtrl.text.trim();
    setState(() {
      _appliedCategory = _selectedCategory;
      _appliedKeyword = kw;
      _appliedFromDate = _fromDateCtrl.text.trim();
      _appliedToDate = _toDateCtrl.text.trim();
      _carouselOffsets.clear();
      _carouselDirections.clear();
      if (kw.isEmpty) {
        _liveSearchResults = null;
        _searchingKeyword = false;
      } else {
        _searchingKeyword = true;
      }
    });

    if (kw.isNotEmpty) {
      final results = await PortalNewsRepository.searchLiveNews(kw);
      if (!mounted || _appliedKeyword != kw) return;
      setState(() {
        _liveSearchResults = results;
        _searchingKeyword = false;
      });
    }
  }

  void _clearFilter() {
    setState(() {
      _keywordCtrl.clear();
      _appliedKeyword = '';
      _liveSearchResults = null;
      _searchingKeyword = false;
      _selectedCategory = PortalNewsCategory.all;
      _appliedCategory = PortalNewsCategory.all;
      _fromDateCtrl.text = '1/1/2026';
      _toDateCtrl.text = '18/12/2026';
      _appliedFromDate = '1/1/2026';
      _appliedToDate = '18/12/2026';
      _carouselOffsets.clear();
      _carouselDirections.clear();
    });
  }

  void _toggleCategoryFilter(PortalNewsCategory cat) {
    setState(() {
      if (_appliedCategory == cat) {
        _selectedCategory = PortalNewsCategory.all;
        _appliedCategory = PortalNewsCategory.all;
      } else {
        _selectedCategory = cat;
        _appliedCategory = cat;
      }
      _carouselOffsets.clear();
      _carouselDirections.clear();
    });
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final now = DateTime.now();
    final initial = _parseDdMmYyyy(ctrl.text) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        ctrl.text = '${picked.day}/${picked.month}/${picked.year}';
      });
    }
  }

  DateTime? _parseDdMmYyyy(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final parts = cleaned.split('/');
    if (parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  String _categoryTitle(PortalNewsCategory cat, bool isVi) {
    return switch (cat) {
      PortalNewsCategory.all => isVi ? 'Tất cả' : 'All Categories',
      PortalNewsCategory.schoolViolence =>
        isVi ? 'Bạo lực học đường' : 'School Violence',
      PortalNewsCategory.cyberSafety =>
        isVi ? 'An toàn không gian mạng' : 'Cyber Safety',
      PortalNewsCategory.counselingSkills =>
        isVi ? 'Tâm lý & Kỹ năng' : 'Counseling & Skills',
      PortalNewsCategory.school =>
        isVi ? 'Thông báo & Hoạt động UEL' : 'UEL Notices & Events',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    if (_inlineSelectedArticle != null) {
      return PortalArticleDetailPage(
        item: _inlineSelectedArticle!,
        onBack: () => setState(() => _inlineSelectedArticle = null),
        onTapReport: widget.onTapCreateReport,
      );
    }
    if (_inlineSubPage == 'safe_zones') {
      return PortalSafeZonesPage(
        onBackHome: () => setState(() => _inlineSubPage = null),
      );
    }
    if (_inlineSubPage == 'handbook') {
      return PortalHandbookPage(
        onBackHome: () => setState(() => _inlineSubPage = null),
        onTapReport: widget.onTapCreateReport,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isDesktop = width >= 980;
        final isMobile = width < 640;

        final activeQuery = (_appliedKeyword.isNotEmpty
                ? _appliedKeyword
                : widget.searchQuery)
            .trim();
        final lowerQuery = activeQuery.toLowerCase();

        final filteredItems = _newsItems.where((item) {
          if (_appliedCategory != PortalNewsCategory.all &&
              item.category != _appliedCategory) {
            return false;
          }
          if (lowerQuery.isEmpty) return true;
          return item.title(isVi).toLowerCase().contains(lowerQuery) ||
              item.summary(isVi).toLowerCase().contains(lowerQuery) ||
              item.sourceName.toLowerCase().contains(lowerQuery) ||
              item.badge(isVi).toLowerCase().contains(lowerQuery);
        }).toList();

        // Khi tìm kiếm theo từ khóa: ưu tiên kết quả live từ Báo Mới, ghép thêm bài khớp sẵn có
        final keywordCombined = <PortalNewsItem>[];
        if (activeQuery.isNotEmpty) {
          final seen = <String>{};
          for (final it in [...?_liveSearchResults, ...filteredItems]) {
            final key = it.title(isVi).toLowerCase().trim();
            if (seen.add(key)) {
              keywordCombined.add(it);
            }
          }
        }

        final sections = <PortalNewsCategory, List<PortalNewsItem>>{};
        if (activeQuery.isEmpty) {
          for (final cat in _orderedCategories) {
            if (_appliedCategory != PortalNewsCategory.all &&
                _appliedCategory != cat) {
              continue;
            }
            final catItems =
                filteredItems.where((e) => e.category == cat).toList();
            if (catItems.isNotEmpty) {
              sections[cat] = catItems;
            }
          }
        }

        final leftColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeroBannerCarousel(isMobile),
            if (!isDesktop) ...[
              const SizedBox(height: 16),
              _SendReportCtaButton(
                isVi: isVi,
                onTap: widget.onTapCreateReport,
              ),
            ],
            const SizedBox(height: 18),
            _buildFilterBar(isVi, isDesktop),
            if (_appliedCategory != PortalNewsCategory.all ||
                activeQuery.isNotEmpty) ...[
              const SizedBox(height: 14),
              _buildActiveFilterNotice(isVi, activeQuery),
            ],
            if (_searchingKeyword || (_loadingNews && _newsItems.isEmpty))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 42),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (activeQuery.isNotEmpty)
              keywordCombined.isEmpty
                  ? _buildEmptyState(isVi)
                  : _buildSmoothCarouselSection(
                      sectionKey: 'search_$activeQuery',
                      heading: isVi
                          ? 'KẾT QUẢ TÌM KIẾM: “$activeQuery” (${keywordCombined.length})'
                          : 'SEARCH RESULTS: “$activeQuery” (${keywordCombined.length})',
                      items: keywordCombined,
                      isVi: isVi,
                      availableWidth: width,
                      actionLabel: isVi ? 'Xóa tìm kiếm' : 'Clear search',
                      onTapAction: _clearFilter,
                    )
            else if (sections.isEmpty)
              _buildEmptyState(isVi)
            else
              ...sections.entries.map(
                (entry) => _buildSmoothCarouselSection(
                  sectionKey: entry.key.name,
                  heading: _categoryTitle(entry.key, isVi).toUpperCase(),
                  items: entry.value,
                  isVi: isVi,
                  availableWidth: width,
                  actionLabel: _appliedCategory == entry.key
                      ? (isVi ? 'Tất cả' : 'Show all')
                      : (isVi ? 'Xem thêm' : 'See more'),
                  onTapAction: () => _toggleCategoryFilter(entry.key),
                ),
              ),
          ],
        );

        final rightSidebar = _buildRightSidebar(
          isVi: isVi,
          isDesktop: isDesktop,
        );

        if (isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leftColumn),
              const SizedBox(width: 27),
              SizedBox(width: 344, child: rightSidebar),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            leftColumn,
            const SizedBox(height: 24),
            rightSidebar,
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 1. HERO BANNER CAROUSEL: 6 ảnh tự động cross-fade mượt mỗi 5 giây
  // ---------------------------------------------------------------------------
  Widget _buildHeroBannerCarousel(bool isMobile) {
    final height = isMobile ? 220.0 : 300.0;
    final currentAsset = _bannerAssets[_currentSlide];

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Cross-fade: hình cũ mờ dần, hình mới hiện ra từ từ (900ms easeInOut)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previousChildren,
                    ?currentChild,
                  ],
                );
              },
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: child,
                );
              },
              child: Image.asset(
                currentAsset,
                key: ValueKey<String>(currentAsset),
                fit: BoxFit.cover,
                width: double.infinity,
                height: height,
                errorBuilder: (_, _, _) => Container(
                  color: PortalColors.navyDark,
                ),
              ),
            ),

            // Gradient rất nhẹ ở cạnh dưới để pagination dots luôn rõ
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 54,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.42),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Nút mũi tên chuyển banner trái/phải
            Positioned(
              left: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: _BannerCircleArrow(
                  icon: Icons.chevron_left_rounded,
                  onTap: () => _goToSlide(_currentSlide - 1),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: _BannerCircleArrow(
                  icon: Icons.chevron_right_rounded,
                  onTap: () => _goToSlide(_currentSlide + 1),
                ),
              ),
            ),

            // 6 Pagination Dots
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_bannerAssets.length, (idx) {
                  final isActive = idx == _currentSlide;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.5),
                    child: InkWell(
                      onTap: () => _goToSlide(idx),
                      customBorder: const CircleBorder(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        width: isActive ? 22 : 9,
                        height: 9,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: isActive
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.45),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.9),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. FILTER BAR (có ô nhập từ khóa tìm kiếm + Từ ngày / Đến ngày + Lĩnh vực)
  // ---------------------------------------------------------------------------
  Widget _buildFilterBar(bool isVi, bool isDesktop) {
    final keywordField = SizedBox(
      height: 42,
      child: TextField(
        controller: _keywordCtrl,
        onSubmitted: (_) => _applyFilter(),
        style: const TextStyle(fontSize: 14, color: PortalColors.textPrimary),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          hintText: isVi
              ? 'Nhập từ khóa tìm kiếm bài báo (VD: bạo lực, lừa đảo, tâm lý)...'
              : 'Search articles by keyword...',
          hintStyle: const TextStyle(
            fontSize: 13.5,
            color: PortalColors.textMuted,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 19,
            color: PortalColors.textMuted,
          ),
          suffixIcon: _keywordCtrl.text.isNotEmpty
              ? IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(
                    Icons.close,
                    size: 16,
                    color: PortalColors.textMuted,
                  ),
                  onPressed: () {
                    setState(() => _keywordCtrl.clear());
                    if (_appliedKeyword.isNotEmpty) _applyFilter();
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: PortalColors.filterBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: PortalColors.filterBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: const BorderSide(color: PortalColors.primaryBlue),
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );

    final searchBtn = SizedBox(
      height: 42,
      child: ElevatedButton.icon(
        onPressed: _applyFilter,
        style: ElevatedButton.styleFrom(
          backgroundColor: PortalColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        icon: const Icon(Icons.search_rounded, size: 17),
        label: Text(
          isVi ? 'Tìm kiếm' : 'Search',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
    );

    final refreshBtn = Tooltip(
      message: isVi ? 'Cập nhật tin mới từ Báo Mới' : 'Refresh live news',
      child: SizedBox(
        height: 42,
        width: 42,
        child: OutlinedButton(
          onPressed:
              _loadingNews ? null : () => _loadLiveNews(forceRefresh: true),
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            foregroundColor: PortalColors.primaryBlue,
            side: const BorderSide(color: PortalColors.filterBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          child: _loadingNews
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 19),
        ),
      ),
    );

    final formContent = Container(
      decoration: BoxDecoration(
        color: PortalColors.filterSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hàng 1: Ô nhập từ khóa + Nút Tìm kiếm + Nút Làm mới
          Row(
            children: [
              Expanded(child: keywordField),
              const SizedBox(width: 10),
              searchBtn,
              const SizedBox(width: 8),
              refreshBtn,
            ],
          ),
          const SizedBox(height: 12),
          // Hàng 2: Từ ngày + Đến ngày + Chọn lĩnh vực
          if (isDesktop)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _FloatingLabelDateInput(
                    label: isVi ? 'Từ ngày' : 'From date',
                    controller: _fromDateCtrl,
                    onTapCalendar: () => _pickDate(_fromDateCtrl),
                    onClear: () => setState(() => _fromDateCtrl.clear()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: _FloatingLabelDateInput(
                    label: isVi ? 'Đến ngày' : 'To date',
                    controller: _toDateCtrl,
                    onTapCalendar: () => _pickDate(_toDateCtrl),
                    onClear: () => setState(() => _toDateCtrl.clear()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: _buildCategoryDropdown(isVi)),
              ],
            )
          else ...[
            _FloatingLabelDateInput(
              label: isVi ? 'Từ ngày' : 'From date',
              controller: _fromDateCtrl,
              onTapCalendar: () => _pickDate(_fromDateCtrl),
              onClear: () => setState(() => _fromDateCtrl.clear()),
            ),
            const SizedBox(height: 10),
            _FloatingLabelDateInput(
              label: isVi ? 'Đến ngày' : 'To date',
              controller: _toDateCtrl,
              onTapCalendar: () => _pickDate(_toDateCtrl),
              onClear: () => setState(() => _toDateCtrl.clear()),
            ),
            const SizedBox(height: 10),
            _buildCategoryDropdown(isVi),
          ],
        ],
      ),
    );

    if (isDesktop) return formContent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: keywordField),
            const SizedBox(width: 8),
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: _applyFilter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PortalColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                child: const Icon(Icons.search_rounded, size: 19),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _mobileFilterOpen = !_mobileFilterOpen),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: PortalColors.textPrimary,
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(
                isVi ? 'Lọc' : 'Filter',
                style:
                    const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        if (_mobileFilterOpen) ...[
          const SizedBox(height: 10),
          formContent,
        ],
      ],
    );
  }

  Widget _buildCategoryDropdown(bool isVi) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: PortalColors.filterBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<PortalNewsCategory>(
          value: _selectedCategory,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: PortalColors.textMuted,
          ),
          style: const TextStyle(
            fontSize: 14,
            color: PortalColors.textSecondary,
            fontFamily: PortalTheme.fontFamily,
          ),
          items: [
            DropdownMenuItem(
              value: PortalNewsCategory.all,
              child: Text(isVi ? 'Chọn lĩnh vực (Tất cả)' : 'All Categories'),
            ),
            ..._orderedCategories.map(
              (cat) => DropdownMenuItem(
                value: cat,
                child: Text(
                  _categoryTitle(cat, isVi),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedCategory = val);
            }
          },
        ),
      ),
    );
  }

  Widget _buildActiveFilterNotice(bool isVi, String query) {
    final parts = <String>[
      if (query.isNotEmpty) '“$query”',
      if (_appliedCategory != PortalNewsCategory.all)
        _categoryTitle(_appliedCategory, isVi),
      if (_appliedFromDate.isNotEmpty || _appliedToDate.isNotEmpty)
        '$_appliedFromDate – $_appliedToDate',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: PortalColors.skyTint,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PortalColors.skyBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontSize: 13.5,
                  color: PortalColors.royalBlue,
                ),
                children: [
                  TextSpan(text: isVi ? 'Đang lọc: ' : 'Filtering: '),
                  TextSpan(
                    text: parts.join(' • '),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            onTap: _clearFilter,
            child: Text(
              isVi ? 'Xóa bộ lọc' : 'Clear filters',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: PortalColors.royalBlue,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isVi) {
    return Container(
      margin: const EdgeInsets.only(top: 28),
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PortalColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 40,
            color: PortalColors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            isVi
                ? 'Không tìm thấy bài báo phù hợp với từ khóa/bộ lọc hiện tại.'
                : 'No articles match the current search/filter.',
            style: const TextStyle(
              fontSize: 15,
              color: PortalColors.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _clearFilter,
            style: ElevatedButton.styleFrom(
              backgroundColor: PortalColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            child: Text(
              isVi ? 'Hiển thị tất cả lĩnh vực' : 'Show all categories',
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. SMOOTH CATEGORY CAROUSEL (3 báo / khung + Slide & Fade animation mượt)
  // ---------------------------------------------------------------------------
  Widget _buildSmoothCarouselSection({
    required String sectionKey,
    required String heading,
    required List<PortalNewsItem> items,
    required bool isVi,
    required double availableWidth,
    required String actionLabel,
    required VoidCallback onTapAction,
  }) {
    final visibleCount = availableWidth >= 900
        ? 3
        : availableWidth >= 600
            ? 2
            : 1;
    final total = items.length;
    final startIdx = (_carouselOffsets[sectionKey] ?? 0) % total;
    final direction = _carouselDirections[sectionKey] ?? 1;
    final showCount = math.min(visibleCount, total);
    final visibleCards = List<PortalNewsItem>.generate(
      showCount,
      (i) => items[(startIdx + i) % total],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: PortalColors.textPrimary,
                    letterSpacing: 0.15,
                  ),
                ),
              ),
              InkWell(
                onTap: onTapAction,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        actionLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: PortalColors.royalBlue,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: PortalColors.royalBlue,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final isIncoming =
                        child.key == ValueKey<String>('$sectionKey-$startIdx');
                    final beginOffset = isIncoming
                        ? Offset(direction * 0.08, 0)
                        : Offset(-direction * 0.08, 0);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: beginOffset,
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Row(
                    key: ValueKey<String>('$sectionKey-$startIdx'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(visibleCards.length, (idx) {
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: idx == 0 ? 0 : 8,
                            right: idx == visibleCards.length - 1 ? 0 : 8,
                          ),
                          child: _PortalReportCard(
                            item: visibleCards[idx],
                            isVi: isVi,
                            onTap: () => _openArticle(visibleCards[idx]),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              if (total > showCount) ...[
                Positioned(
                  left: -14,
                  child: _CarouselNavCircleButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: isVi ? 'Xem trước' : 'Previous',
                    onTap: () {
                      setState(() {
                        _carouselDirections[sectionKey] = -1;
                        _carouselOffsets[sectionKey] =
                            (startIdx - 1 + total) % total;
                      });
                    },
                  ),
                ),
                Positioned(
                  right: -14,
                  child: _CarouselNavCircleButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: isVi ? 'Xem tiếp' : 'Next',
                    onTap: () {
                      setState(() {
                        _carouselDirections[sectionKey] = 1;
                        _carouselOffsets[sectionKey] = (startIdx + 1) % total;
                      });
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. RIGHT SIDEBAR: GỬI TIN BÁO + TIỆN ÍCH & TRA CỨU (theo Mobile SVPS)
  // ---------------------------------------------------------------------------
  Widget _buildRightSidebar({
    required bool isVi,
    required bool isDesktop,
  }) {
    final utilities = [
      (
        Icons.support_agent_rounded,
        const Color(0xFF0B6EDB),
        isVi ? 'Tư vấn tâm lý 1-1' : '1-on-1 Counseling',
        isVi
            ? 'Trò chuyện bảo mật với chuyên viên UEL'
            : 'Confidential chat with UEL counselors',
        widget.onTapCounseling,
      ),
      (
        Icons.location_on_rounded,
        const Color(0xFF1AA06A),
        isVi ? 'Điểm an toàn (Safe Zones)' : 'Campus Safe Zones',
        isVi
            ? 'Phòng CTSV, Trạm Y tế, Chốt an ninh 24/7'
            : 'Student Affairs, Medical & 24/7 Security',
        () {
          if (widget.onTapSafeZones != null) {
            widget.onTapSafeZones!();
          } else {
            setState(() => _inlineSubPage = 'safe_zones');
          }
        },
      ),
      (
        Icons.menu_book_rounded,
        const Color(0xFFD97706),
        isVi ? 'Cẩm nang an toàn học đường' : 'Safety Handbook',
        isVi
            ? 'Hướng dẫn lưu chứng cứ & ứng phó BLHĐ'
            : 'Evidence preservation & response guide',
        () {
          if (widget.onTapHandbook != null) {
            widget.onTapHandbook!();
          } else {
            setState(() => _inlineSubPage = 'handbook');
          }
        },
      ),
      (
        Icons.sos_rounded,
        PortalColors.sosRed,
        isVi ? 'Tín hiệu SOS khẩn cấp 24/7' : '24/7 Emergency SOS',
        isVi
            ? 'Gửi vị trí GPS — phản hồi dưới 15 phút'
            : 'Send GPS alert — <15 min SLA',
        widget.onTapSos,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isDesktop) ...[
          _SendReportCtaButton(
            isVi: isVi,
            onTap: widget.onTapCreateReport,
          ),
          const SizedBox(height: 20),
        ],

        // Card 1: TRA CỨU TIN BÁO ẨN DANH
        _SidebarCardContainer(
          title: isVi ? 'TRA CỨU TIN BÁO ẨN DANH' : 'TRACK ANONYMOUS REPORT',
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isVi
                      ? 'Nhập mã ANON-xxxx để kiểm tra tiến độ xử lý & bổ sung thông tin (không cần đăng nhập):'
                      : 'Enter your ANON-xxxx code to check status without signing in:',
                  style: const TextStyle(
                    fontSize: 13,
                    color: PortalColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _inlineAnonCtrl,
                          style: const TextStyle(fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'VD: ANON-1234',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: PortalColors.filterBorder,
                              ),
                            ),
                          ),
                          onSubmitted: (val) =>
                              widget.onTapTrackCode(val.trim()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 40,
                      child: ElevatedButton(
                        onPressed: () =>
                            widget.onTapTrackCode(_inlineAnonCtrl.text.trim()),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: PortalColors.primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Text(
                          isVi ? 'Tra cứu' : 'Track',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Card 2: TIỆN ÍCH AN TOÀN HỌC ĐƯỜNG
        _SidebarCardContainer(
          title: isVi
              ? 'TIỆN ÍCH AN TOÀN HỌC ĐƯỜNG'
              : 'CAMPUS SAFETY UTILITIES',
          child: Column(
            children: List.generate(utilities.length, (index) {
              final u = utilities[index];
              final bgColor =
                  index.isOdd ? PortalColors.surfaceLow : Colors.white;
              return Column(
                children: [
                  if (index > 0)
                    const Divider(height: 1, color: PortalColors.divider),
                  Material(
                    color: bgColor,
                    child: InkWell(
                      onTap: u.$5,
                      hoverColor: PortalColors.skyTint,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: u.$2.withValues(alpha: 0.13),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(u.$1, size: 19, color: u.$2),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.$3,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: PortalColors.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    u.$4,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: PortalColors.textMuted,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: PortalColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// SUB-WIDGETS
// =============================================================================

class _BannerCircleArrow extends StatelessWidget {
  const _BannerCircleArrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.32),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _SendReportCtaButton extends StatelessWidget {
  const _SendReportCtaButton({required this.isVi, required this.onTap});

  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PortalColors.ctaBannerBlue,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 60,
          width: double.infinity,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/portal/send-petition-bg.png'),
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/portal/sending-icon.png',
                width: 26,
                height: 19,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  isVi ? 'GỬI TIN BÁO' : 'SUBMIT REPORT',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingLabelDateInput extends StatelessWidget {
  const _FloatingLabelDateInput({
    required this.label,
    required this.controller,
    required this.onTapCalendar,
    required this.onClear,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onTapCalendar;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: 42,
          child: TextField(
            controller: controller,
            style: const TextStyle(
              fontSize: 14,
              color: PortalColors.textPrimary,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              hintText: 'dd/mm/yyyy',
              contentPadding: const EdgeInsets.only(
                left: 12,
                right: 34,
                top: 10,
                bottom: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: const BorderSide(color: PortalColors.filterBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: const BorderSide(color: PortalColors.filterBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: const BorderSide(color: PortalColors.primaryBlue),
              ),
              suffixIcon: controller.text.isNotEmpty
                  ? IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: PortalColors.textMuted,
                      ),
                      onPressed: onClear,
                    )
                  : IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.calendar_today_outlined,
                        size: 15,
                        color: PortalColors.textMuted,
                      ),
                      onPressed: onTapCalendar,
                    ),
            ),
          ),
        ),
        Positioned(
          top: -7,
          left: 10,
          child: Container(
            color: PortalColors.filterSurface,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: PortalColors.textMuted,
                height: 1.0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PortalReportCard extends StatefulWidget {
  const _PortalReportCard({
    required this.item,
    required this.isVi,
    required this.onTap,
  });

  final PortalNewsItem item;
  final bool isVi;
  final VoidCallback onTap;

  @override
  State<_PortalReportCard> createState() => _PortalReportCardState();
}

class _PortalReportCardState extends State<_PortalReportCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isVi = widget.isVi;
    final isVerified = item.category == PortalNewsCategory.school ||
        item.category == PortalNewsCategory.counselingSkills;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _hovered
                ? PortalColors.royalBlue.withValues(alpha: 0.45)
                : PortalColors.cardBorder,
          ),
          boxShadow: [
            BoxShadow(
              color: _hovered
                  ? const Color(0x1C000000)
                  : const Color(0x0F000000),
              blurRadius: _hovered ? 12 : 4,
              offset: Offset(0, _hovered ? 5 : 1),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Navy Header Bar (#12488E)
                Container(
                  color: PortalColors.cardHeaderNavy,
                  constraints: const BoxConstraints(minHeight: 44),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.badge(isVi),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
                // Card Image với hiệu ứng zoom nhẹ mượt khi hover
                Container(
                  height: 175,
                  width: double.infinity,
                  clipBehavior: Clip.hardEdge,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFF3F4F6)),
                    ),
                  ),
                  child: AnimatedScale(
                    scale: _hovered ? 1.04 : 1.0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: _NewsCoverImage(
                      imageUrl: item.imageUrl,
                      assetPath: item.effectiveAsset,
                      height: 175,
                      accentColor: item.accentColor,
                    ),
                  ),
                ),
                // Card Body
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: isVerified
                              ? PortalColors.successBg
                              : PortalColors.infoBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isVerified
                              ? (isVi ? 'Chính thống' : 'Verified')
                              : (isVi ? 'Tin mới' : 'Latest'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isVerified
                                ? PortalColors.successGreen
                                : PortalColors.infoBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.title(isVi),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: PortalColors.textDark,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 13.5,
                            color: PortalColors.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.publishedDate,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PortalColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.newspaper_outlined,
                              size: 14,
                              color: PortalColors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.sourceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PortalColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CarouselNavCircleButton extends StatelessWidget {
  const _CarouselNavCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFE5E7EB)),
        ),
        elevation: 2,
        shadowColor: const Color(0x26000000),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 18, color: PortalColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _SidebarCardContainer extends StatelessWidget {
  const _SidebarCardContainer({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PortalColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: PortalColors.sidebarHeaderBlue,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            alignment: Alignment.center,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _NewsCoverImage extends StatelessWidget {
  const _NewsCoverImage({
    required this.imageUrl,
    required this.assetPath,
    required this.height,
    required this.accentColor,
  });

  final String imageUrl;
  final String assetPath;
  final double height;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _assetFallback(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            height: height,
            color: PortalColors.surfaceLow,
            alignment: Alignment.center,
            child: const Icon(
              Icons.image_outlined,
              size: 28,
              color: PortalColors.textMuted,
            ),
          );
        },
      );
    }
    return _assetFallback();
  }

  Widget _assetFallback() {
    return Image.asset(
      assetPath,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        height: height,
        color: accentColor.withValues(alpha: 0.10),
        alignment: Alignment.center,
        child: Icon(
          Icons.article_outlined,
          size: 36,
          color: accentColor.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
