import re

dash_path = r'front-end\lib\features\dashboard\presentation\dashboard_screen.dart'
teach_path = r'front-end\lib\features\dashboard\presentation\teacher_dashboard_screen.dart'

new_dialog_code = '''  void _openGoogleMapsSearchDialog() {
    registerGMapEmbedView('gmap-interactive-view');
    final searchCtrl = TextEditingController(text: _searchMapController.text);

    final quickPlaces = [
      {
        'name': s.isVi ? 'Trường Đại học Kinh tế - Luật (UEL)' : 'University of Economics and Law (UEL)',
        'address': s.isVi ? '669 Quốc lộ 1A, Linh Xuân, TP. Thủ Đức' : '669 Highway 1A, Linh Xuan, Thu Duc City',
        'gps': _gpsCoordsDisplay.isNotEmpty ? _gpsCoordsDisplay : '10.887033, 106.783206',
        'tag': s.isVi ? 'Trường Đại học Kinh tế - Luật (UEL)' : 'University of Economics and Law (UEL)',
      },
      {
        'name': s.isVi ? 'KTX khu B' : 'Dormitory Zone B',
        'address': s.isVi ? 'Khu đô thị ĐHQG-HCM, Dĩ An - Thủ Đức' : 'VNU-HCM Urban Area, Di An - Thu Duc',
        'gps': '10.882500, 106.782100',
        'tag': s.isVi ? 'KTX khu B' : 'Dormitory Zone B',
      },
      {
        'name': s.isVi ? 'KTX khu A' : 'Dormitory Zone A',
        'address': s.isVi ? 'Đường Tạ Quang Bửu, Linh Trung, Thủ Đức' : 'Ta Quang Buu St, Linh Trung, Thu Duc',
        'gps': '10.878100, 106.797500',
        'tag': s.isVi ? 'KTX khu A' : 'Dormitory Zone A',
      },
      {
        'name': s.isVi ? 'Trường Đại học Sư phạm Kỹ thuật (UTE)' : 'University of Technology and Education (UTE)',
        'address': s.isVi ? '1 Võ Văn Ngân, Linh Chiểu, TP. Thủ Đức' : '1 Vo Van Ngan, Linh Chieu, Thu Duc City',
        'gps': '10.850632, 106.772091',
        'tag': s.isVi ? 'Trường Đại học Sư phạm Kỹ thuật (UTE)' : 'University of Technology and Education (UTE)',
      },
    ];

    Map<String, String> selectedPlace = quickPlaces.firstWhere(
      (p) => p['name']!.toLowerCase() == _searchMapController.text.trim().toLowerCase(),
      orElse: () => quickPlaces.first,
    );
    updateGMapEmbedUrl(selectedPlace['gps']!);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960, maxHeight: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF033877).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.map_rounded, color: Color(0xFF033877), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.isVi ? 'Google Maps - Tra cứu & Xác định vị trí' : 'Google Maps - Search & Location Picker',
                                style: const TextStyle(
                                  color: Color(0xFF033877),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              Text(
                                s.isVi ? 'Xem bản đồ trực quan, tra cứu địa điểm hoặc chọn vị trí nhanh' : 'Interactive visual map, search places or select quick spots',
                                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: searchCtrl,
                                autofocus: true,
                                onSubmitted: (val) {
                                  final q = val.trim();
                                  if (q.isNotEmpty) {
                                    setDialogState(() {
                                      selectedPlace = {
                                        'name': q,
                                        'address': q,
                                        'gps': _gpsCoordsDisplay,
                                        'tag': q,
                                      };
                                    });
                                    updateGMapEmbedUrl(q);
                                  }
                                },
                                decoration: InputDecoration(
                                  hintText: s.isVi ? 'Nhập tên địa điểm, phòng học, tòa nhà, địa chỉ...' : 'Enter location name, room, building, address...',
                                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF033877)),
                                  suffixIcon: searchCtrl.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.close_rounded, size: 18),
                                          onPressed: () {
                                            searchCtrl.clear();
                                            setDialogState(() {});
                                          },
                                        )
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFF033877), width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: () {
                                final q = searchCtrl.text.trim();
                                if (q.isNotEmpty) {
                                  setDialogState(() {
                                    selectedPlace = {
                                      'name': q,
                                      'address': q,
                                      'gps': _gpsCoordsDisplay,
                                      'tag': q,
                                    };
                                  });
                                  updateGMapEmbedUrl(q);
                                }
                              },
                              icon: const Icon(Icons.travel_explore_rounded, size: 18, color: Colors.white),
                              label: Text(s.isVi ? 'Tìm trên Map' : 'Search Map', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF033877),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Text(
                                s.isVi ? 'Vị trí nhanh:' : 'Quick spots:',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                              ),
                              const SizedBox(width: 8),
                              ...quickPlaces.map((p) {
                                final isSelected = p['name'] == selectedPlace['name'];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    label: Text(
                                      p['tag']!,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isSelected ? Colors.white : const Color(0xFF033877),
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: isSelected ? const Color(0xFF033877) : const Color(0xFF033877).withValues(alpha: 0.06),
                                    side: BorderSide(
                                      color: isSelected ? const Color(0xFF033877) : const Color(0xFFCBD5E1),
                                      width: isSelected ? 1.5 : 1.0,
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    onPressed: () async {
                                      String targetGps = p['gps']!;
                                      if (p['tag']!.contains('UEL')) {
                                        try {
                                          final liveGps = await getLocationWeb();
                                          if (liveGps != null) {
                                            final clean = liveGps.replaceAll('Tọa độ GPS: ', '').replaceAll('GPS: ', '').trim();
                                            if (clean.isNotEmpty) {
                                              targetGps = clean;
                                            }
                                          }
                                        } catch (_) {}
                                      }
                                      setDialogState(() {
                                        selectedPlace = {
                                          ...p,
                                          'gps': targetGps,
                                        };
                                        searchCtrl.text = p['name']!;
                                      });
                                      updateGMapEmbedUrl(targetGps);
                                    },
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                          color: const Color(0xFFF1F5F9),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: kIsWeb
                            ? const HtmlElementView(viewType: 'gmap-interactive-view')
                            : const Center(child: Text('Google Maps View (Web)')),
                      ),
                    ),
                  ),

                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.pin_drop_rounded, color: Color(0xFFEA4335), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selectedPlace['name']!,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${selectedPlace['address']!} • Tọa độ GPS: ${selectedPlace['gps']!}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          child: Text(s.isVi ? 'Đóng' : 'Close', style: const TextStyle(color: Color(0xFF64748B))),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _searchMapController.text = selectedPlace['name']!;
                              _gpsCoordsDisplay = selectedPlace['gps']!;
                              _locationController.text = '${selectedPlace['name']!} (GPS: ${selectedPlace['gps']!})';
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.check_circle_rounded, size: 18, color: Colors.white),
                          label: Text(s.isVi ? 'Xác nhận vị trí này' : 'Confirm this location', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF033877),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
'''

for path, marker in [(dash_path, '  void _showEditLocationDialog'), (teach_path, '  Future<void> _pickFiles')]:
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()

    pattern_dialog = re.compile(r'  void _openGoogleMapsSearchDialog\(\) \{.*?(?=' + marker + r')', re.DOTALL)
    content = pattern_dialog.sub(new_dialog_code + '\n', content)

    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)

    print(f"Applied final dialog to {path}")
