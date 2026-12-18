import 'package:flutter/material.dart';

import '../data/case_service.dart';

/// Danh sách loại vụ việc đồng bộ mã với Web Giáo viên (`web_teacher`) và AI Engine.
class MobileIncidentTypes {
  MobileIncidentTypes._();

  static const String autoDetect = '';

  static const Map<String, (String, String)> items = {
    'xuc_pham': ('Xúc phạm, lăng mạ', 'Insult / verbal abuse'),
    'co_lap': ('Cô lập, tẩy chay', 'Social exclusion'),
    'de_doa': ('Đe dọa, ép buộc', 'Threat / coercion'),
    'bao_luc_the_chat': ('Bạo lực thể chất', 'Physical violence'),
    'xam_hai_tinh_duc': ('Quấy rối, xâm hại tình dục', 'Sexual harassment / abuse'),
    'vi_pham_khac': ('Vi phạm nội quy khác', 'Other misconduct'),
  };

  static String label(String code, {bool isEn = false}) {
    if (code == autoDetect) {
      return isEn
          ? 'Not sure / let staff classify'
          : 'Chưa rõ / để cán bộ phân loại';
    }
    final pair = items[code];
    if (pair == null) return code;
    return isEn ? pair.$2 : pair.$1;
  }
}

/// Dữ liệu người liên quan đính kèm báo cáo (tùy chọn).
class ReportPeople {
  final PersonRef? victim;
  final List<PersonRef> accused;
  final String accusedDescription;

  const ReportPeople({
    this.victim,
    this.accused = const [],
    this.accusedDescription = '',
  });

  static const empty = ReportPeople();

  ReportPeople copyWith({
    PersonRef? victim,
    bool clearVictim = false,
    List<PersonRef>? accused,
    String? accusedDescription,
  }) =>
      ReportPeople(
        victim: clearVictim ? null : (victim ?? this.victim),
        accused: accused ?? this.accused,
        accusedDescription: accusedDescription ?? this.accusedDescription,
      );
}

/// Khối "Phân loại vụ việc" & "Người liên quan (không bắt buộc)" trên Mobile Học sinh,
/// đồng bộ cấu trúc với form của Web Giáo viên và trường DB (`incident_type`, `victim`, `accused`, `accused_description`).
class ReportClassificationSection extends StatefulWidget {
  const ReportClassificationSection({
    super.key,
    required this.incidentType,
    required this.people,
    required this.isEn,
    required this.onIncidentTypeChanged,
    required this.onPeopleChanged,
    required this.searchPeople,
  });

  final String incidentType;
  final ReportPeople people;
  final bool isEn;
  final ValueChanged<String> onIncidentTypeChanged;
  final ValueChanged<ReportPeople> onPeopleChanged;
  final Future<List<PersonRef>> Function(String query) searchPeople;

  @override
  State<ReportClassificationSection> createState() =>
      _ReportClassificationSectionState();
}

class _ReportClassificationSectionState
    extends State<ReportClassificationSection> {
  late final TextEditingController _accusedDescCtrl =
      TextEditingController(text: widget.people.accusedDescription);
  int _victimFieldKey = 0;
  int _accusedFieldKey = 0;

  @override
  void didUpdateWidget(covariant ReportClassificationSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.people.accusedDescription != _accusedDescCtrl.text) {
      _accusedDescCtrl.text = widget.people.accusedDescription;
    }
  }

  @override
  void dispose() {
    _accusedDescCtrl.dispose();
    super.dispose();
  }

  String _t(String vi, String en) => widget.isEn ? en : vi;

  Future<Iterable<PersonRef>> _searchOptions(
    TextEditingValue value, {
    Set<int> excludeIds = const {},
  }) async {
    if (value.text.trim().length < 2) return const [];
    try {
      final found = await widget.searchPeople(value.text);
      return found.where((p) => !excludeIds.contains(p.id));
    } catch (_) {
      return const [];
    }
  }

  Widget _buildSearchField({
    required Key key,
    required String label,
    required IconData icon,
    required Set<int> excludeIds,
    required ValueChanged<PersonRef> onSelected,
  }) {
    return Autocomplete<PersonRef>(
      key: key,
      displayStringForOption: (p) => p.label,
      optionsBuilder: (v) => _searchOptions(v, excludeIds: excludeIds),
      onSelected: onSelected,
      fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
        controller: controller,
        focusNode: focusNode,
        style: const TextStyle(color: Color(0xFF0A2F5D), fontSize: 13.5),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          labelText: label,
          hintText: _t(
            'Gõ ít nhất 2 ký tự của tên',
            'Type at least 2 letters of the name',
          ),
          labelStyle: const TextStyle(color: Color(0xFF53709F), fontSize: 13),
          hintStyle: const TextStyle(color: Color(0xFF8AA5C7), fontSize: 12),
          prefixIcon: Icon(icon, color: const Color(0xFF0B3B78), size: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
          ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
        ),
      ),
    );
  }

  Widget _personChip(PersonRef p, VoidCallback onDeleted) => InputChip(
        label: Text(
          p.label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0A2F5D),
          ),
        ),
        onDeleted: onDeleted,
        backgroundColor: const Color(0xFFEFF6FF),
        side: const BorderSide(color: Color(0xFFBFDBFE)),
      );

  @override
  Widget build(BuildContext context) {
    final isEn = widget.isEn;
    final allCodes = [
      MobileIncidentTypes.autoDetect,
      ...MobileIncidentTypes.items.keys,
    ];
    final currentLabel = MobileIncidentTypes.label(
      widget.incidentType,
      isEn: isEn,
    );
    final people = widget.people;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3ECFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.hub_outlined,
                color: Color(0xFF0B3B78),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                _t('Phân loại vụ việc', 'Incident Classification'),
                style: const TextStyle(
                  color: Color(0xFF0A2F5D),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PopupMenuButton<String>(
            offset: const Offset(0, 50),
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFDBE7FF)),
            ),
            onSelected: widget.onIncidentTypeChanged,
            itemBuilder: (_) => allCodes.map((code) {
              final selected = code == widget.incidentType;
              return PopupMenuItem<String>(
                value: code,
                child: Text(
                  MobileIncidentTypes.label(code, isEn: isEn),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? const Color(0xFF0B6EDB)
                        : const Color(0xFF0A2F5D),
                  ),
                ),
              );
            }).toList(),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: _t('Loại vụ việc', 'Incident Type'),
                labelStyle: const TextStyle(
                  color: Color(0xFF53709F),
                  fontSize: 12.5,
                ),
                prefixIcon: const Icon(
                  Icons.hub_outlined,
                  color: Color(0xFF0B3B78),
                  size: 20,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.incidentType.isNotEmpty)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onIncidentTypeChanged(
                          MobileIncidentTypes.autoDetect,
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.close_rounded,
                            size: 17,
                            color: Color(0xFF8AA5C7),
                          ),
                        ),
                      ),
                    const Icon(
                      Icons.arrow_drop_down_rounded,
                      color: Color(0xFF53709F),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
              ),
              child: Text(
                currentLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF0A2F5D),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _t(
              'Người liên quan (không bắt buộc)',
              'People involved (optional)',
            ),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: Color(0xFF0A2F5D),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _t(
              'Giúp nhà trường nhận ra khi cùng một người bị phản ánh nhiều lần. Người bị phản ánh không xem được báo cáo này.',
              'Helps staff notice when the same person is reported repeatedly. Reported people cannot see this report.',
            ),
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF53709F),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          if (people.victim != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(
                    _t('Nạn nhân:', 'Victim:'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF53709F),
                    ),
                  ),
                  _personChip(
                    people.victim!,
                    () => widget.onPeopleChanged(
                      people.copyWith(clearVictim: true),
                    ),
                  ),
                ],
              ),
            )
          else
            _buildSearchField(
              key: ValueKey('victim-$_victimFieldKey'),
              label: _t('Nạn nhân (tìm theo tên)', 'Victim (search by name)'),
              icon: Icons.person_outline_rounded,
              excludeIds: const {},
              onSelected: (p) {
                setState(() => _victimFieldKey++);
                widget.onPeopleChanged(people.copyWith(victim: p));
              },
            ),
          const SizedBox(height: 10),
          if (people.accused.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in people.accused)
                    _personChip(
                      p,
                      () => widget.onPeopleChanged(
                        people.copyWith(
                          accused: people.accused
                              .where((x) => x != p)
                              .toList(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          _buildSearchField(
            key: ValueKey('accused-$_accusedFieldKey'),
            label: _t(
              'Người bị phản ánh (tìm theo tên, chọn được nhiều)',
              'Reported person(s) (search by name)',
            ),
            icon: Icons.person_search_outlined,
            excludeIds: people.accused.map((p) => p.id).toSet(),
            onSelected: (p) {
              setState(() => _accusedFieldKey++);
              widget.onPeopleChanged(
                people.copyWith(accused: [...people.accused, p]),
              );
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _accusedDescCtrl,
            maxLength: 255,
            onChanged: (text) => widget.onPeopleChanged(
              people.copyWith(accusedDescription: text),
            ),
            style: const TextStyle(color: Color(0xFF0A2F5D), fontSize: 13.5),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              labelText: _t(
                'Không tìm thấy tài khoản? Ghi tên / biệt danh / lớp',
                'No account found? Name / nickname / class',
              ),
              labelStyle: const TextStyle(
                color: Color(0xFF53709F),
                fontSize: 13,
              ),
              prefixIcon: const Icon(
                Icons.edit_note_rounded,
                color: Color(0xFF0B3B78),
                size: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
              ),
              isDense: true,
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
