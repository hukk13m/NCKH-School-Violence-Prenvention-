import 'package:flutter/material.dart';
import '../data/case_service.dart';

class HistoryPanel extends StatefulWidget {
  final String userId;
  final int refreshTrigger;

  const HistoryPanel({super.key, required this.userId, required this.refreshTrigger});

  @override
  State<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends State<HistoryPanel> {
  final CaseService _caseService = CaseService();
  List<CaseModel> _cases = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(covariant HistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _isLoading = true);
    final data = await _caseService.fetchCases(userId: widget.userId);
    if (mounted) setState(() { _cases = data; _isLoading = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_cases.isEmpty) return const Center(child: Text('Chưa có báo cáo nào.', style: TextStyle(color: Colors.grey)));

    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _cases.length,
        itemBuilder: (context, index) {
          final c = _cases[index];
          final isSos = c.reportType == 'SOS';

          return Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Badge ID & Loại
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSos ? Colors.red.withOpacity(0.1) : Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '#${c.id} - ${c.incidentType}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: isSos ? Colors.red : Colors.blue,
                          ),
                        ),
                      ),
                      // Badge Trạng thái
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(c.status, style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Vị trí
                  Row(
                    children: [
                      const Icon(Icons.location_on, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(child: Text(c.location, style: const TextStyle(fontSize: 13, color: Colors.black87), overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Mô tả
                  Text(c.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),

                  // File đính kèm (nếu có)
                  if (c.evidences.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: c.evidences.map((e) => Chip(
                        avatar: Icon(e.fileType.contains('image') ? Icons.image : Icons.attachment, size: 14),
                        label: Text(e.fileName, style: const TextStyle(fontSize: 11)),
                        backgroundColor: Colors.grey.shade100,
                        side: BorderSide.none,
                      )).toList(),
                    ),
                  ]
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}