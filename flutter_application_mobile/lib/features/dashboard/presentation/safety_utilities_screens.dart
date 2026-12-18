import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/news_feed_service.dart';
export '../data/news_feed_service.dart';

/// Kho dữ liệu tương thích ngược cho Thông báo & Tin tức chính thống.
class SchoolAnnouncementsData {
  static List<AnnouncementItem> get items => NewsFeedService.cachedOrFallback;

  static String categoryLabel(AnnouncementCategory cat, {bool isEn = false}) =>
      NewsFeedService.categoryLabel(cat, isEn: isEn);
}

/// Hiển thị ảnh thu nhỏ của tin tức: ưu tiên ảnh báo chính thống (`imageUrl`),
/// tự động fallback về ảnh chuyên mục cục bộ (`assetImagePath`) để không bao giờ bị mất hình.
class AnnouncementThumbnail extends StatelessWidget {
  const AnnouncementThumbnail({
    super.key,
    required this.item,
    this.width,
    this.height = 110,
    this.borderRadius = 12,
  });

  final AnnouncementItem item;
  final double? width;
  final double height;
  final double borderRadius;

  static const Map<String, String> _baseImageHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/124.0.0.0 Mobile Safari/537.36',
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
  };

  Map<String, String> _headersFor(String url) {
    final articleUri = Uri.tryParse(item.articleUrl ?? '');
    if (articleUri != null && articleUri.hasScheme && articleUri.host.isNotEmpty) {
      return {
        ..._baseImageHeaders,
        'Referer': '${articleUri.scheme}://${articleUri.host}/',
      };
    }
    return _baseImageHeaders;
  }

  @override
  Widget build(BuildContext context) {
    final url = item.imageUrl?.trim();
    final assetPath =
        (item.assetImagePath != null && item.assetImagePath!.isNotEmpty)
            ? item.assetImagePath!
            : NewsFeedService.defaultAssetFor(item.category);

    Widget iconFallback() => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                item.accentColor.withValues(alpha: 0.16),
                const Color(0xFFEFF6FF),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Icon(item.icon, color: item.accentColor, size: 30),
          ),
        );

    Widget loadingPlaceholder() => Container(
          width: width,
          height: height,
          color: const Color(0xFFEAF0F8),
          child: const Center(
            child: Icon(
              Icons.image_outlined,
              color: Color(0xFF94A3B8),
              size: 26,
            ),
          ),
        );

    Widget assetFallback() => Image.asset(
          assetPath,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => iconFallback(),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: url != null && url.isNotEmpty
          ? Image.network(
              url,
              width: width,
              height: height,
              fit: BoxFit.cover,
              headers: _headersFor(url),
              errorBuilder: (_, _, _) => assetFallback(),
              loadingBuilder: (ctx, child, progress) {
                if (progress == null) return child;
                return loadingPlaceholder();
              },
            )
          : assetFallback(),
    );
  }
}

/// Mở trực tiếp bài báo chính thống trên trình duyệt nếu có `articleUrl`,
/// đồng thời fallback về modal chi tiết khi ở môi trường không hỗ trợ trình duyệt.
Future<void> openAnnouncementItem(
  BuildContext context,
  AnnouncementItem item,
) async {
  final rawUrl = item.articleUrl?.trim();
  if (rawUrl != null && rawUrl.isNotEmpty) {
    final uri = Uri.tryParse(rawUrl);
    if (uri != null) {
      try {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      } catch (_) {
        // Fallback sang modal chi tiết bên dưới nếu không mở được trình duyệt.
      }
    }
  }
  if (context.mounted) {
    showAnnouncementDetailSheet(context, item);
  }
}

/// Mở modal chi tiết cho một bài thông báo / tin tức (kèm ảnh và nút mở link gốc).
void showAnnouncementDetailSheet(BuildContext context, AnnouncementItem item) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD5E2F5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AnnouncementThumbnail(
                item: item,
                width: double.infinity,
                height: 170,
                borderRadius: 16,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: item.accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.icon, size: 14, color: item.accentColor),
                        const SizedBox(width: 5),
                        Text(
                          item.badgeLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: item.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    item.publishedDate,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF718CB0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0A2F5D),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                item.content,
                style: const TextStyle(
                  fontSize: 14.5,
                  color: Color(0xFF1F3C68),
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 18),
              if (item.articleUrl != null && item.articleUrl!.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final uri = Uri.tryParse(item.articleUrl!);
                      if (uri != null) {
                        try {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        } catch (_) {}
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                      item.sourceName != null
                          ? 'Đọc bài gốc (${item.sourceName})'
                          : 'Đọc bài viết gốc',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0B3B78),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0B3B78),
                    side: const BorderSide(color: Color(0xFFDCE7FA)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Đóng',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Màn hình danh sách đầy đủ Thông báo & Tin tức (bấm từ "Xem tất cả").
class AllAnnouncementsScreen extends StatefulWidget {
  const AllAnnouncementsScreen({
    super.key,
    this.initialCategory = AnnouncementCategory.all,
  });

  final AnnouncementCategory initialCategory;

  @override
  State<AllAnnouncementsScreen> createState() => _AllAnnouncementsScreenState();
}

class _AllAnnouncementsScreenState extends State<AllAnnouncementsScreen> {
  late AnnouncementCategory _selectedCategory;
  List<AnnouncementItem> _items = NewsFeedService.cachedOrFallback;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _refreshNews();
  }

  Future<void> _refreshNews({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    final fresh = await NewsFeedService().fetchOfficialNews(
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    setState(() {
      _items = fresh;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == AnnouncementCategory.all
        ? _items
        : _items.where((e) => e.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B78),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Thông báo & Tin tức',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại tin mới',
            onPressed: _loading ? null : () => _refreshNews(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: AnnouncementCategory.values.map((cat) {
                  final selected = cat == _selectedCategory;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(NewsFeedService.categoryLabel(cat)),
                      selected: selected,
                      selectedColor: const Color(0xFF1565C0),
                      backgroundColor: const Color(0xFFF4F7FB),
                      labelStyle: TextStyle(
                        color:
                            selected ? Colors.white : const Color(0xFF0B3B78),
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      side: BorderSide(
                        color: selected
                            ? const Color(0xFF1565C0)
                            : const Color(0xFFE2E8F0),
                      ),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _refreshNews(forceRefresh: true),
              child: ColoredBox(
                color: Colors.white,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 22,
                    color: Color(0xFFE2E8F0),
                  ),
                  itemBuilder: (ctx, i) {
                    final item = filtered[i];
                    return InkWell(
                      onTap: () => openAnnouncementItem(ctx, item),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnnouncementThumbnail(
                              item: item,
                              width: 104,
                              height: 84,
                              borderRadius: 10,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          item.badgeLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: item.accentColor,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        item.publishedDate,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0A2F5D),
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.summary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF475569),
                                      height: 1.35,
                                    ),
                                  ),
                                  if (item.sourceName != null) ...[
                                    const SizedBox(height: 5),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.open_in_new_rounded,
                                          size: 12,
                                          color: Color(0xFF1565C0),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.sourceName!,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF1565C0),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Điểm an toàn trong/quanh khuôn viên trường học.
class _SafeZonePoint {
  const _SafeZonePoint({
    required this.name,
    required this.type,
    required this.address,
    required this.phone,
    required this.location,
    required this.icon,
    required this.color,
  });

  final String name;
  final String type;
  final String address;
  final String phone;
  final LatLng location;
  final IconData icon;
  final Color color;
}

/// Màn hình Tiện ích "Khu vực an toàn" theo bố cục Split-View (Bản đồ + Danh sách)
/// tham khảo từ màn Tra cứu cơ quan công an của SOS ANTT.
class SafeZonesScreen extends StatefulWidget {
  const SafeZonesScreen({super.key});

  @override
  State<SafeZonesScreen> createState() => _SafeZonesScreenState();
}

class _SafeZonesScreenState extends State<SafeZonesScreen> {
  static const LatLng _campusCenter = LatLng(10.8706, 106.7782);

  static const List<_SafeZonePoint> _zones = [
    _SafeZonePoint(
      name: 'Chốt Bảo vệ Cổng chính UEL',
      type: 'Bảo vệ',
      address: 'Số 669 Quốc lộ 1, P. Linh Xuân, TP. Thủ Đức',
      phone: '02837244555',
      location: LatLng(10.8702, 106.7775),
      icon: Icons.security_rounded,
      color: Color(0xFF0B6EDB),
    ),
    _SafeZonePoint(
      name: 'Phòng Y tế & Sơ cứu (Tòa A)',
      type: 'Y tế',
      address: 'Tầng trệt Tòa A - Khuôn viên UEL',
      phone: '115',
      location: LatLng(10.8709, 106.7786),
      icon: Icons.local_hospital_rounded,
      color: Color(0xFF1AA06A),
    ),
    _SafeZonePoint(
      name: 'Phòng Tư vấn Tâm lý & CTSV',
      type: 'Tư vấn',
      address: 'Phòng A.104 - Khu Hiệu bộ UEL',
      phone: '02837244550',
      location: LatLng(10.8712, 106.7780),
      icon: Icons.support_agent_rounded,
      color: Color(0xFFD97706),
    ),
    _SafeZonePoint(
      name: 'Công an Phường Linh Xuân',
      type: 'Công an',
      address: 'Số 10 đường số 5, P. Linh Xuân, TP. Thủ Đức',
      phone: '113',
      location: LatLng(10.8742, 106.7751),
      icon: Icons.local_police_rounded,
      color: Color(0xFFCF3C3C),
    ),
  ];

  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedType = 'Tất cả';
  _SafeZonePoint? _focusedZone;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _callNumber(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _focusOnMap(_SafeZonePoint zone) {
    setState(() => _focusedZone = zone);
    _mapController.move(zone.location, 17.0);
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = _zones.where((z) {
      final matchType = _selectedType == 'Tất cả' || z.type == _selectedType;
      final matchQuery = query.isEmpty ||
          z.name.toLowerCase().contains(query) ||
          z.address.toLowerCase().contains(query);
      return matchType && matchQuery;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D4D8A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Khu vực an toàn',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 240,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: const MapOptions(
                    initialCenter: _campusCenter,
                    initialZoom: 16.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=vi',
                      userAgentPackageName: 'com.uel.svps',
                    ),
                    MarkerLayer(
                      markers: filtered.map((z) {
                        final isSelected = _focusedZone?.name == z.name;
                        return Marker(
                          point: z.location,
                          width: isSelected ? 46 : 38,
                          height: isSelected ? 46 : 38,
                          child: GestureDetector(
                            onTap: () => _focusOnMap(z),
                            child: Container(
                              decoration: BoxDecoration(
                                color: z.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: z.color.withValues(alpha: 0.35),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              child: Icon(
                                z.icon,
                                color: Colors.white,
                                size: isSelected ? 22 : 18,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 3,
                    shadowColor: const Color(0xFF0B3B78).withValues(alpha: 0.2),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        setState(() => _focusedZone = null);
                        _mapController.move(_campusCenter, 16.0);
                      },
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.my_location_rounded,
                          color: Color(0xFF0B3B78),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Tìm chốt bảo vệ, phòng y tế, công an...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFDCE7FA)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFDCE7FA)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Tất cả', 'Bảo vệ', 'Y tế', 'Tư vấn', 'Công an']
                        .map((type) {
                      final selected = _selectedType == type;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(type),
                          selected: selected,
                          selectedColor: const Color(0xFF0B6EDB),
                          backgroundColor: Colors.white,
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFF0A2F5D),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedType = type),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final z = filtered[i];
                final isSelected = _focusedZone?.name == z.name;
                return InkWell(
                  onTap: () => _focusOnMap(z),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? z.color
                            : const Color(0xFFE3ECFF),
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: z.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(z.icon, color: z.color),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                z.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: Color(0xFF0A2F5D),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                z.address,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF53709F),
                                ),
                              ),
                              const SizedBox(height: 5),
                              GestureDetector(
                                onTap: () => _callNumber(z.phone),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.call_rounded,
                                      size: 14,
                                      color: Color(0xFFCF3C3C),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      z.phone,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFCF3C3C),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Xem trên bản đồ',
                          onPressed: () => _focusOnMap(z),
                          icon: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: z.color.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.location_on_rounded,
                              color: z.color,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HandbookTopic {
  const _HandbookTopic({
    required this.category,
    required this.title,
    required this.icon,
    required this.color,
    required this.steps,
  });

  final String category;
  final String title;
  final IconData icon;
  final Color color;
  final List<String> steps;
}

/// Màn hình Tiện ích "Cẩm nang kỹ năng" an toàn học đường.
class HandbookScreen extends StatefulWidget {
  const HandbookScreen({super.key});

  @override
  State<HandbookScreen> createState() => _HandbookScreenState();
}

class _HandbookScreenState extends State<HandbookScreen> {
  static const List<_HandbookTopic> _topics = [
    _HandbookTopic(
      category: 'Bạo lực học đường',
      title: 'Cách ứng phó khi bị đe dọa hoặc hành hung',
      icon: Icons.shield_rounded,
      color: Color(0xFFCF3C3C),
      steps: [
        'Giữ bình tĩnh, di chuyển ngay về khu vực đông người, chốt bảo vệ hoặc phòng giáo viên.',
        'Nhấn nút SOS tròn ở thanh dưới cùng (hoặc lắc máy 6 lần nếu đã bật SOS tự động) để phát còi và gửi GPS.',
        'Không xóa tin nhắn/cuộc gọi đe dọa; chụp ảnh vết thương hoặc ghi âm để đính kèm vào Tin báo.',
        'Liên hệ ngay Phòng Tư vấn tâm lý hoặc GVCN để được bảo vệ và hỗ trợ tâm lý.',
      ],
    ),
    _HandbookTopic(
      category: 'An toàn mạng',
      title: 'Phòng tránh bắt nạt mạng & tống tiền hình ảnh',
      icon: Icons.security_update_warning_rounded,
      color: Color(0xFF0B6EDB),
      steps: [
        'Tuyệt đối không chuyển tiền hoặc gửi thêm ảnh/thông tin nhạy cảm theo yêu cầu của kẻ xấu.',
        'Chụp màn hình toàn bộ đoạn chat, đường link, tài khoản đối tượng trước khi chặn.',
        'Bật xác thực 2 lớp cho tài khoản mạng xã hội và email trường.',
        'Tạo tin báo ẩn danh kèm ảnh chụp màn hình để nhà trường và cơ quan chức năng can thiệp.',
      ],
    ),
    _HandbookTopic(
      category: 'PCCC & Thoát hiểm',
      title: 'Kỹ năng thoát hiểm khi có cháy nổ tại giảng đường',
      icon: Icons.local_fire_department_rounded,
      color: Color(0xFFD97706),
      steps: [
        'Bấm chuông báo cháy gần nhất và gọi ngay 114 hoặc Bảo vệ trường.',
        'Không sử dụng thang máy; di chuyển theo lối cầu thang bộ có biển chỉ dẫn EXIT.',
        'Dùng khăn ướt che mũi miệng và cúi thấp người khi đi qua vùng có khói.',
        'Tập trung tại sân trống theo hướng dẫn của lực lượng PCCC/bảo vệ.',
      ],
    ),
    _HandbookTopic(
      category: 'Sơ cứu nhanh',
      title: 'Sơ cứu cơ bản trước khi nhân viên y tế tới',
      icon: Icons.medical_services_rounded,
      color: Color(0xFF1AA06A),
      steps: [
        'Đảm bảo hiện trường an toàn trước khi tiếp cận nạn nhân; gọi Phòng Y tế / 115 ngay lập tức.',
        'Với vết thương chảy máu: dùng gạc sạch hoặc vải sạch ép trực tiếp lên vết thương.',
        'Với trường hợp ngất xỉu: đặt nằm nghiêng an toàn, nới lỏng cổ áo và theo dõi nhịp thở.',
        'Không tự ý cho nạn nhân uống nước hoặc di chuyển nếu nghi ngờ chấn thương cột sống.',
      ],
    ),
  ];

  String _selectedCat = 'Tất cả';

  @override
  Widget build(BuildContext context) {
    final categories = [
      'Tất cả',
      'Bạo lực học đường',
      'An toàn mạng',
      'PCCC & Thoát hiểm',
      'Sơ cứu nhanh',
    ];
    final filtered = _selectedCat == 'Tất cả'
        ? _topics
        : _topics.where((t) => t.category == _selectedCat).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D4D8A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Cẩm nang kỹ năng',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categories.map((cat) {
                  final selected = cat == _selectedCat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      selectedColor: const Color(0xFF0B6EDB),
                      backgroundColor: const Color(0xFFF4F8FF),
                      labelStyle: TextStyle(
                        color:
                            selected ? Colors.white : const Color(0xFF0A2F5D),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedCat = cat),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (ctx, i) {
                final topic = filtered[i];
                return Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: Color(0xFFE3ECFF)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: Theme.of(ctx).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      initiallyExpanded: i == 0,
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: topic.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(topic.icon, color: topic.color),
                      ),
                      title: Text(
                        topic.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: Color(0xFF0A2F5D),
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          topic.category,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: topic.color,
                          ),
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: List.generate(topic.steps.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: topic.color.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: topic.color,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  topic.steps[idx],
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF1F3C68),
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
