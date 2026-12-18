/// Danh sách lựa chọn chuẩn của SVPS: API/DB chỉ trao đổi MÃ, giao diện tra tên Việt/Anh ở đây.
/// Phải khớp với backend/cases/choices.py và nhãn AI trong svps_model_pack/svps_config.json.
class ChoiceLabels {
  ChoiceLabels._();

  /// Loại vụ việc (trùng mã nhãn AI). Thứ tự = thứ tự hiển thị trong form.
  static const Map<String, (String, String)> incidentTypes = {
    'xuc_pham': ('Xúc phạm, lăng mạ', 'Insult / verbal abuse'),
    'co_lap': ('Cô lập, tẩy chay', 'Social exclusion'),
    'de_doa': ('Đe dọa, ép buộc', 'Threat / coercion'),
    'bao_luc_the_chat': ('Bạo lực thể chất', 'Physical violence'),
    'xam_hai_tinh_duc': ('Quấy rối, xâm hại tình dục', 'Sexual harassment / abuse'),
    'vi_pham_khac': ('Vi phạm nội quy khác', 'Other misconduct'),
    'khong_vi_pham': ('Không vi phạm', 'No violation'),
  };

  /// Giá trị gửi lên khi người báo chọn "để AI nhận diện" (backend lưu null rồi điền nhãn AI).
  static const String autoDetect = '';

  static const Map<String, (String, String)> levels = {
    'low': ('Thấp', 'Low'),
    'medium': ('Trung bình', 'Medium'),
    'high': ('Cao', 'High'),
    'critical': ('Khẩn cấp', 'Critical'),
  };

  static const Map<String, (String, String)> statuses = {
    'new': ('Mới tiếp nhận', 'New'),
    'in_progress': ('Đang thụ lý', 'In Progress'),
    'escalated': ('Chuyển cấp khẩn cấp', 'Escalated'),
    'resolved': ('Đã giải quyết', 'Resolved'),
    'closed': ('Đã đóng hồ sơ', 'Closed'),
  };

  static const Map<String, (String, String)> reportTypes = {
    'report': ('Phản ánh', 'Report'),
    'sos': ('SOS khẩn cấp', 'SOS'),
    'staff_report': ('Cán bộ / giáo viên báo cáo', 'Staff report'),
  };

  static const Map<String, (String, String)> aiFlags = {
    'tu_hai': ('Nguy cơ tự hại', 'Self-harm risk'),
    'nguy_hiem_tuc_thoi': ('Nguy hiểm tức thời', 'Immediate danger'),
    'vu_khi': ('Có vũ khí', 'Weapon involved'),
    // Luật nâng mức của backend (ai_engine/keywords.py)
    'sos': ('Báo cáo SOS', 'SOS report'),
    'kw_tu_hai': ('Từ khóa tự gây hại', 'Self-harm keywords'),
    'kw_khan_cap': ('Từ khóa sự việc đang xảy ra', 'Ongoing-emergency keywords'),
    'kw_vu_khi': ('Từ khóa có vũ khí', 'Weapon keywords'),
    'kw_xam_hai': ('Từ khóa xâm hại / quấy rối tình dục', 'Sexual harassment keywords'),
    'kw_phat_tan': ('Từ khóa phát tán hình ảnh riêng tư', 'Private image sharing keywords'),
    'kw_bao_luc': ('Từ khóa bạo lực / đe dọa trực tiếp', 'Direct violence / threat keywords'),
    'kw_cu_the': ('Lời đe dọa kèm thời gian / địa điểm', 'Threat with time / place'),
  };

  static String _pick(Map<String, (String, String)> m, String code, bool isVi, String empty) {
    if (code.isEmpty) return empty;
    final v = m[code];
    if (v == null) return code; // giá trị lạ: hiện nguyên mã để dễ phát hiện
    return isVi ? v.$1 : v.$2;
  }

  static String incident(String code, {bool isVi = true}) {
    if (code.isEmpty) return isVi ? 'Chưa phân loại' : 'Unclassified';
    final direct = incidentTypes[code];
    if (direct != null) return isVi ? direct.$1 : direct.$2;
    const extra = <String, (String, String)>{
      'normal': ('Bình thường', 'Normal'),
      'insult': ('Xúc phạm', 'Insult'),
      'body_shaming': ('Miệt thị ngoại hình', 'Body shaming'),
      'social_exclusion': ('Cô lập xã hội', 'Social exclusion'),
      'hate_speech': ('Kỳ thị / thù ghét', 'Hate speech'),
      'cyberbullying': ('Bắt nạt mạng', 'Cyberbullying'),
      'threat': ('Đe dọa', 'Threat'),
      'self_harm': ('Nguy cơ tự gây hại', 'Self-harm risk'),
      'General': ('Chung', 'General'),
      'general': ('Chung', 'General'),
      'Physical Violence': ('Bạo lực thể chất', 'Physical Violence'),
      'physical_violence': ('Bạo lực thể chất', 'Physical Violence'),
      'Verbal Abuse': ('Xúc phạm / Lăng mạ', 'Verbal Abuse'),
      'verbal_abuse': ('Xúc phạm / Lăng mạ', 'Verbal Abuse'),
      'Cyberbullying': ('Bắt nạt mạng', 'Cyberbullying'),
      'Threat': ('Đe dọa', 'Threat'),
      'Vandalism': ('Phá hoại tài sản', 'Vandalism'),
      'vandalism': ('Phá hoại tài sản', 'Vandalism'),
      'Harassment': ('Quấy rối', 'Harassment'),
      'harassment': ('Quấy rối', 'Harassment'),
      'Bullying': ('Bắt nạt học đường', 'Bullying'),
      'bullying': ('Bắt nạt học đường', 'Bullying'),
      'Theft': ('Trộm cắp tài sản', 'Theft'),
      'theft': ('Trộm cắp tài sản', 'Theft'),
      'Discrimination': ('Phân biệt đối xử', 'Discrimination'),
      'discrimination': ('Phân biệt đối xử', 'Discrimination'),
      'Other': ('Vi phạm khác', 'Other'),
      'other': ('Vi phạm khác', 'Other'),
    };
    final matched = extra[code] ?? extra[code.toLowerCase()];
    if (matched != null) return isVi ? matched.$1 : matched.$2;
    return code;
  }

  static String department(String raw, {bool isVi = true}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    const map = <String, (String, String)>{
      'faculty of economics': ('Khoa Kinh tế', 'Faculty of Economics'),
      'faculty of law': ('Khoa Luật', 'Faculty of Law'),
      'faculty of information systems': ('Khoa Hệ thống Thông tin', 'Faculty of Information Systems'),
      'faculty of business administration': ('Khoa Quản trị Kinh doanh', 'Faculty of Business Administration'),
      'faculty of finance and banking': ('Khoa Tài chính - Ngân hàng', 'Faculty of Finance and Banking'),
      'faculty of accounting and auditing': ('Khoa Kế toán - Kiểm toán', 'Faculty of Accounting and Auditing'),
      'faculty of international economic relations': ('Khoa Kinh tế Đối ngoại', 'Faculty of International Economic Relations'),
      'faculty of economic mathematics': ('Khoa Toán Kinh tế', 'Faculty of Economic Mathematics'),
      'faculty of economic law': ('Khoa Luật Kinh tế', 'Faculty of Economic Law'),
      'student affairs office': ('Phòng Công tác Sinh viên', 'Student Affairs Office'),
    };
    final matched = map[trimmed.toLowerCase()];
    if (matched != null) return isVi ? matched.$1 : matched.$2;
    return trimmed;
  }
  static String level(String code, {bool isVi = true}) => _pick(levels, code, isVi, '');
  static String status(String code, {bool isVi = true}) => _pick(statuses, code, isVi, '');
  static String reportType(String code, {bool isVi = true}) => _pick(reportTypes, code, isVi, '');
  static String flag(String code, {bool isVi = true}) => _pick(aiFlags, code, isVi, '');

  static bool isDone(String status) => status == 'resolved' || status == 'closed';
  static bool isHighRisk(String level) => level == 'high' || level == 'critical';
}
