import 'package:flutter/material.dart';

import '../../../../core/constants/choice_labels.dart';
import '../../data/case_service.dart';

/// Ô chọn dạng dropdown có nút xóa (dùng chung trong form phản ánh).
class CustomDropdownField extends StatelessWidget {
  final String label;
  final String value;
  final IconData prefixIcon;
  final List<String> items;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const CustomDropdownField({super.key, 
    required this.label,
    required this.value,
    required this.prefixIcon,
    required this.items,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      offset: const Offset(0, 52),
      constraints: const BoxConstraints(maxHeight: 280, minWidth: 260),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFCBD5E1)),
      ),
      elevation: 6,
      color: Colors.white,
      tooltip: '',
      clipBehavior: Clip.antiAlias,
      onSelected: onChanged,
      itemBuilder: (ctx) => items.map((item) {
        final isSelected = item == value;
        return PopupMenuItem<String>(
          value: item,
          height: 42,
          padding: EdgeInsets.zero,
          child: Container(
            width: double.infinity,
            height: 42,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: isSelected ? const Color(0xFF033877).withValues(alpha: 0.1) : Colors.transparent,
            child: Text(
              item,
              style: TextStyle(
                color: isSelected ? const Color(0xFF033877) : const Color(0xFF1E293B),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                fontSize: 13.5,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }).toList(),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
          prefixIcon: Icon(prefixIcon, color: const Color(0xFF033877), size: 20),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
              const SizedBox(width: 8),
            ],
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF033877), width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        child: Text(
          value,
          style: const TextStyle(color: Color(0xFF1E293B), fontSize: 14),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Ô chọn loại vụ việc: các loại vi phạm hoặc "Chưa rõ" (hệ thống tự phân loại, cán bộ xác nhận).
/// [value] là mã loại (ChoiceLabels.autoDetect = để AI nhận diện); [onChanged] trả về mã.
class IncidentTypeDropdown extends StatelessWidget {
  const IncidentTypeDropdown({super.key, required this.value, required this.isVi, required this.onChanged});

  final String value;
  final bool isVi;
  final ValueChanged<String> onChanged;

  // Người báo không chọn "Không vi phạm"
  static final List<String> _codes = ChoiceLabels.incidentTypes.keys.where((c) => c != 'khong_vi_pham').toList();

  String _label(String code) => code == ChoiceLabels.autoDetect
      ? (isVi ? 'Chưa rõ / để cán bộ phân loại' : 'Not sure / let staff classify')
      : ChoiceLabels.incident(code, isVi: isVi);

  @override
  Widget build(BuildContext context) {
    return CustomDropdownField(
      label: isVi ? 'Loại vụ việc' : 'Incident Type',
      value: _label(value),
      prefixIcon: Icons.hub_outlined,
      items: [_label(ChoiceLabels.autoDetect), ..._codes.map(_label)],
      onChanged: (val) => onChanged(_codes.firstWhere((c) => _label(c) == val, orElse: () => ChoiceLabels.autoDetect)),
      onClear: () => onChanged(ChoiceLabels.autoDetect),
    );
  }
}

/// Người liên quan trong báo cáo: nạn nhân, người bị phản ánh (tài khoản) và tên ghi tay.
class ReportPeople {
  final PersonRef? victim;
  final List<PersonRef> accused;
  final String accusedDescription;

  const ReportPeople({this.victim, this.accused = const [], this.accusedDescription = ''});

  static const empty = ReportPeople();

  ReportPeople copyWith({PersonRef? victim, bool clearVictim = false, List<PersonRef>? accused, String? accusedDescription}) =>
      ReportPeople(
        victim: clearVictim ? null : (victim ?? this.victim),
        accused: accused ?? this.accused,
        accusedDescription: accusedDescription ?? this.accusedDescription,
      );
}

/// Ô chọn nạn nhân và người bị phản ánh (tùy chọn). Thông tin này giúp hệ thống nhận ra
/// cùng một người bị phản ánh nhiều lần (thành phần F, H của điểm nguy cơ).
class ReportPeopleFields extends StatefulWidget {
  const ReportPeopleFields({
    super.key,
    required this.value,
    required this.onChanged,
    required this.search,
    required this.isVi,
  });

  final ReportPeople value;
  final ValueChanged<ReportPeople> onChanged;
  final Future<List<PersonRef>> Function(String query) search;
  final bool isVi;

  @override
  State<ReportPeopleFields> createState() => _ReportPeopleFieldsState();
}

class _ReportPeopleFieldsState extends State<ReportPeopleFields> {
  late final TextEditingController _description = TextEditingController(text: widget.value.accusedDescription);
  // Đổi key để xóa chữ trong ô tìm sau khi đã chọn
  int _victimFieldKey = 0;
  int _accusedFieldKey = 0;

  @override
  void didUpdateWidget(covariant ReportPeopleFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.accusedDescription != _description.text) {
      _description.text = widget.value.accusedDescription; // form được reset sau khi gửi
    }
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String t(String vi, String en) => widget.isVi ? vi : en;

  Future<Iterable<PersonRef>> _options(TextEditingValue v, {Set<int> exclude = const {}}) async {
    if (v.text.trim().length < 2) return const [];
    try {
      final found = await widget.search(v.text);
      return found.where((p) => !exclude.contains(p.id));
    } catch (_) {
      return const []; // lỗi mạng: không chặn việc gửi báo cáo
    }
  }

  Widget _searchField({required Key key, required String label, required IconData icon,
      required Set<int> exclude, required ValueChanged<PersonRef> onSelected}) {
    return Autocomplete<PersonRef>(
      key: key,
      displayStringForOption: (p) => p.label,
      optionsBuilder: (v) => _options(v, exclude: exclude),
      onSelected: onSelected,
      fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
        controller: controller,
        focusNode: focusNode,
        decoration: InputDecoration(
          labelText: label,
          hintText: t('Gõ ít nhất 2 ký tự của tên', 'Type at least 2 letters of the name'),
          labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
          prefixIcon: Icon(icon, color: const Color(0xFF033877), size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          isDense: true,
        ),
      ),
    );
  }

  Widget _chip(PersonRef p, VoidCallback onDeleted) => InputChip(
        label: Text(p.label, style: const TextStyle(fontSize: 12.5)),
        onDeleted: onDeleted,
        backgroundColor: const Color(0xFFEFF6FF),
        side: const BorderSide(color: Color(0xFFBFDBFE)),
      );

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Người liên quan (không bắt buộc)', 'People involved (optional)'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF1E293B)),
        ),
        const SizedBox(height: 4),
        Text(
          t('Giúp nhà trường nhận ra khi cùng một người bị phản ánh nhiều lần. Người bị phản ánh không xem được báo cáo này.',
              'Helps staff notice when the same person is reported repeatedly. Reported people cannot see this report.'),
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 12),
        if (v.victim != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text(t('Nạn nhân: ', 'Victim: '), style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
              _chip(v.victim!, () => widget.onChanged(v.copyWith(clearVictim: true))),
            ]),
          )
        else
          _searchField(
            key: ValueKey('victim-$_victimFieldKey'),
            label: t('Nạn nhân (tìm theo tên)', 'Victim (search by name)'),
            icon: Icons.person_outline,
            exclude: const {},
            onSelected: (p) {
              setState(() => _victimFieldKey++);
              widget.onChanged(v.copyWith(victim: p));
            },
          ),
        const SizedBox(height: 12),
        if (v.accused.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in v.accused)
                _chip(p, () => widget.onChanged(v.copyWith(accused: v.accused.where((x) => x != p).toList()))),
            ]),
          ),
        _searchField(
          key: ValueKey('accused-$_accusedFieldKey'),
          label: t('Người bị phản ánh (tìm theo tên, chọn được nhiều)', 'Reported person(s) (search by name)'),
          icon: Icons.person_search_outlined,
          exclude: v.accused.map((p) => p.id).toSet(),
          onSelected: (p) {
            setState(() => _accusedFieldKey++);
            widget.onChanged(v.copyWith(accused: [...v.accused, p]));
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          maxLength: 255,
          onChanged: (text) => widget.onChanged(v.copyWith(accusedDescription: text)),
          decoration: InputDecoration(
            labelText: t('Không tìm thấy tài khoản? Ghi tên / biệt danh / lớp', 'No account found? Name / nickname / class'),
            labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            prefixIcon: const Icon(Icons.edit_note, color: Color(0xFF033877), size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            isDense: true,
            counterText: '',
          ),
        ),
      ],
    );
  }
}
