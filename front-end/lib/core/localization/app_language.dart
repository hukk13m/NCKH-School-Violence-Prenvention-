import 'package:flutter/material.dart';
import '../../features/auth/domain/auth_models.dart';
import '../../features/dashboard/presentation/web_utils/web_utils.dart';
import '../constants/choice_labels.dart';

export '../../features/auth/domain/auth_models.dart' show AppLocale;

class AppLanguage {
  static final AppLanguage instance = AppLanguage._();

  AppLanguage._() {
    _initLocale();
  }

  late final ValueNotifier<AppLocale> localeNotifier;

  void _initLocale() {
    final saved = getSavedLocaleWeb();
    final initial = (saved == 'en') ? AppLocale.en : AppLocale.vi;
    localeNotifier = ValueNotifier<AppLocale>(initial);
  }

  AppLocale get currentLocale => localeNotifier.value;
  bool get isVietnamese => localeNotifier.value == AppLocale.vi;
  bool get isEnglish => localeNotifier.value == AppLocale.en;
  AppStrings get s => AppStrings(localeNotifier.value);

  void setLocale(AppLocale locale) {
    if (localeNotifier.value != locale) {
      localeNotifier.value = locale;
      saveLocaleWeb(locale == AppLocale.en ? 'en' : 'vi');
    }
  }

  void toggle() {
    setLocale(isVietnamese ? AppLocale.en : AppLocale.vi);
  }
}

class AppStrings {
  final AppLocale locale;
  const AppStrings(this.locale);

  bool get isVi => locale == AppLocale.vi;

  String get brandTitle => isVi ? 'AN TOÀN HỌC ĐƯỜNG' : 'CAMPUS SAFETY';
  String get brandSubtitle => isVi ? 'HỆ THỐNG GIÁM SÁT VÀ BẢO VỆ' : 'SAFETY & VIOLATION DETECTOR';
  String get studentPortal => isVi ? 'CỔNG SINH VIÊN' : 'STUDENT PORTAL';
  String get teacherPortal => isVi ? 'CỔNG GIẢNG VIÊN' : 'TEACHER PORTAL';
  String get adminPortal => isVi ? 'CỔNG QUẢN TRỊ' : 'ADMIN PORTAL';
  String get currentLangName => isVi ? 'Tiếng Việt' : 'English';
  String get otherLangName => isVi ? 'English' : 'Tiếng Việt';
  String get flag => isVi ? '🇻🇳' : '🇬🇧';
  String get otherFlag => isVi ? '🇬🇧' : '🇻🇳';
  String get notifications => isVi ? 'Thông báo' : 'Notifications';
  String get logout => isVi ? 'Đăng xuất' : 'Sign Out';
  String get myAccount => isVi ? 'Tài khoản' : 'Account';
  String get adminDb => 'Admin DB';
  String get refresh => isVi ? 'Làm mới' : 'Refresh';

  String get studentTabReport => isVi ? 'BÁO CÁO VI PHẠM' : 'REPORT INCIDENT';
  String get studentTabSos => isVi ? 'KHẨN CẤP' : 'EMERGENCY BEACON';
  String get studentTabHistory => isVi ? 'LỊCH SỬ BÁO CÁO' : 'REPORT HISTORY';
  String get studentTabChat => isVi ? 'TƯ VẤN VÀ HỖ TRỢ' : 'CONSULTATION & SUPPORT';

  String get teacherTabOverview => isVi ? 'TỔNG QUAN' : 'OVERVIEW';
  String get teacherTabCreate => isVi ? 'BÁO CÁO VI PHẠM' : 'REPORT INCIDENT';
  String get teacherTabSos => isVi ? 'ĐIỀU PHỐI CỨU HỘ KHẨN CẤP' : 'EMERGENCY DISPATCH';
  String get teacherTabHandled => isVi ? 'QUẢN LÝ HỒ SƠ' : 'CASE MANAGEMENT';
  String get teacherTabChat => isVi ? 'KÊNH TRAO ĐỔI' : 'ADVISORY CHAT';

  String get reportHeader => isVi ? 'TIẾP NHẬN BÁO CÁO VI PHẠM HỌC ĐƯỜNG' : 'CAMPUS VIOLATION INCIDENT REPORT';
  String get reportSubHeader => isVi
      ? 'Hệ thống AI tiếp nhận phản ánh bạo lực, gian lận, quấy rối và các nguy cơ mất an toàn.'
      : 'AI-assisted system receiving reports on violence, cheating, harassment, and campus threats.';
  String get incidentTypeLabel => isVi ? 'Loại sự việc hoặc hành vi vi phạm' : 'Incident Category';
  String get priorityLabel => isVi ? 'Mức độ ưu tiên' : 'Priority Level';
  String get locationLabel => isVi ? 'Địa điểm xảy ra sự việc' : 'Incident Location';
  String get locationHint => isVi ? 'Ví dụ: Phòng 302, Tòa A, Sân bóng, Ký túc xá...' : 'e.g. Room 302, Hall A, Sports Ground, Dormitory...';
  String get descriptionLabel => isVi ? 'Mô tả chi tiết diễn biến sự việc' : 'Detailed Incident Description';
  String get descriptionHint => isVi
      ? 'Mô tả rõ thời gian, người liên quan, hành vi vi phạm và các thông tin cần can thiệp...'
      : 'Describe time, individuals involved, misconduct, and urgent interventions needed...';
  String get voiceToText => isVi ? 'Ghi lời nói' : 'Voice to Text';
  String get voiceListening => isVi ? 'Đang lắng nghe...' : 'Listening...';
  String get recordAudio => isVi ? 'Ghi âm sự việc' : 'Record Audio';
  String get stopRecording => isVi ? 'Dừng ghi âm' : 'Stop Recording';
  String get takePhoto => isVi ? 'Chụp ảnh' : 'Take Photo';
  String get attachFile => isVi ? 'Tải tệp đính kèm' : 'Attach Files';
  String get getGps => isVi ? 'Lấy vị trí định vị GPS' : 'Get GPS Location';
  String get submitReportBtn => isVi ? 'Gửi báo cáo sự cố' : 'Submit Incident Report';
  String get anonymousOption => isVi ? 'Báo cáo ẩn danh' : 'Anonymous Report';

  String get sosHeader => isVi ? 'TRUNG TÂM PHÁT TÍN HIỆU CẦU CỨU KHẨN CẤP' : 'EMERGENCY RESCUE BEACON CENTER';
  String get sosSubHeader => isVi
      ? 'Nhấn nút gửi tín hiệu khi đang bị đe dọa trực tiếp, bạo lực thể xác hoặc nguy cơ cần can thiệp tức thì!'
      : 'Dispatch beacon in case of direct threats, physical violence, or extreme emergency needing immediate response!';
  String get sosButtonText => isVi ? 'GỬI TÍN HIỆU CẦU CỨU KHẨN CẤP' : 'DISPATCH EMERGENCY RESCUE BEACON';
  String get sosSentSuccess => isVi ? 'Đã gửi tín hiệu cứu hộ khẩn cấp tới Ban Quản trị!' : 'Emergency signal dispatched successfully!';

  // status / priority nhận MÃ từ API (new, in_progress... / low, medium, high, critical)
  String status(String s) => ChoiceLabels.status(s.trim(), isVi: isVi);
  String priority(String p) => ChoiceLabels.level(p.trim(), isVi: isVi);
  String incident(String code) => ChoiceLabels.incident(code.trim(), isVi: isVi);
  String reportType(String code) => ChoiceLabels.reportType(code.trim(), isVi: isVi);

  String get kpiTotalCases => isVi ? 'Tổng số vụ việc' : 'Total Incidents';
  String get kpiSosCases => isVi ? 'Ca khẩn cấp' : 'Emergency Cases';
  String get kpiInProgress => isVi ? 'Đang can thiệp' : 'In Progress';
  String get kpiResolved => isVi ? 'Đã giải quyết' : 'Resolved';
  String get searchHint => isVi ? 'Tìm kiếm vụ việc, người báo, địa điểm...' : 'Search cases, reporter, location...';
  String get filterAll => isVi ? 'Tất cả' : 'All';
  String get filterNew => isVi ? 'Mới tiếp nhận' : 'New';
  String get filterInProgress => isVi ? 'Đang thụ lý' : 'In Progress';
  String get filterResolved => isVi ? 'Đã giải quyết' : 'Resolved';
  String get filterClosed => isVi ? 'Đã đóng hồ sơ' : 'Closed';

  String get colId => isVi ? 'Mã' : 'ID';
  String get colIncident => isVi ? 'Hành vi vi phạm' : 'Incident Type';
  String get colReporter => isVi ? 'Người phản ánh' : 'Reporter';
  String get colLocation => isVi ? 'Địa điểm' : 'Location';
  String get colTime => isVi ? 'Thời gian' : 'Time';
  String get colPriority => isVi ? 'Ưu tiên' : 'Priority';
  String get colStatus => isVi ? 'Trạng thái' : 'Status';
  String get colRiskScore => isVi ? 'Rủi ro AI' : 'Risk Score';
  String get colActions => isVi ? 'Thao tác' : 'Actions';

  String get sosDispatchTitle => isVi ? 'TRUNG TÂM ĐIỀU PHỐI CỨU HỘ KHẨN CẤP' : 'EMERGENCY RESCUE DISPATCH CENTER';
  String sosDispatchSub(int count) => isVi
      ? 'CÁC TÍN HIỆU CẦU CỨU VÀ NGUY CƠ KHẨN CẤP: $count VỤ VIỆC'
      : 'EMERGENCY BEACONS AND HIGH-RISK INCIDENTS: $count CASES';
  String get noSosTitle => isVi ? 'Hiện không có tín hiệu cứu hộ hoặc nguy cơ khẩn cấp nào' : 'No emergency signals at this time';
  String get noSosDesc => isVi
      ? 'Tất cả các ca khẩn cấp và nguy cơ cao đều đã được điều phối xử lý an toàn.'
      : 'All emergency signals and high-risk cases have been safely resolved.';

  String get handledCasesTitle => isVi ? 'QUẢN LÝ TOÀN BỘ HỒ SƠ VỤ VIỆC' : 'CAMPUS CASE AND INCIDENT MANAGEMENT';
  String handledCasesSub(int count) => isVi
      ? 'TỔNG SỐ HỒ SƠ ĐÃ GHI NHẬN: $count HỒ SƠ'
      : 'ALL RECORDED CASES: $count CASES';
  String get noHandledTitle => isVi ? 'Chưa có hồ sơ nào ở trạng thái hoàn tất lưu trữ' : 'No cases currently archived as resolved';
  String get noHandledDesc => isVi
      ? 'Các vụ việc sau khi can thiệp giải quyết hoặc đóng hồ sơ sẽ được lưu trữ tại đây.'
      : 'Cases will be archived here once interventions are resolved or closed.';



  String get caseDetailHeaderTitle => isVi ? 'HỒ SƠ VỤ VIỆC VÀ THÔNG TIN TIẾP NHẬN' : 'CASE RECORD AND INTAKE INFORMATION';
  String get caseDetailHeaderSub => isVi ? 'Chi tiết thông tin gốc của vụ việc theo mô hình CSDL Cổng Quản trị' : 'Original incident details based on Admin database model';
  String get lblCaseId => isVi ? 'MÃ VỤ VIỆC' : 'CASE ID';
  String get lblReporter => isVi ? 'NGƯỜI BÁO CÁO' : 'REPORTER';
  String get lblReportType => isVi ? 'LOẠI BÁO CÁO' : 'REPORT TYPE';
  String get lblIncidentType => isVi ? 'LOẠI VI PHẠM' : 'INCIDENT TYPE';
  String get lblPriorityField => isVi ? 'MỨC ĐỘ ƯU TIÊN' : 'PRIORITY';
  String get lblLocationField => isVi ? 'VỊ TRÍ ĐỊA ĐIỂM' : 'LOCATION';
  String get lblStatusField => isVi ? 'TRẠNG THÁI HIỆN TẠI' : 'CURRENT STATUS';
  String get lblCreatedAtField => isVi ? 'NGÀY TẠO' : 'CREATED AT';
  String get lblDescriptionField => isVi ? 'NỘI DUNG PHẢN ÁNH CHI TIẾT:' : 'DETAILED DESCRIPTION:';
  String get lblEvidencesField => isVi ? 'TỆP ĐÍNH KÈM VÀ MINH CHỨNG SỐ:' : 'ATTACHMENTS AND DIGITAL EVIDENCE:';
  String get lblNoEvidencesText => isVi ? 'Chưa có tệp đính kèm nào' : 'No attachments or evidence files uploaded';
  String get xaiTableTitle => isVi ? 'BẢNG MINH CHỨNG TÍNH ĐIỂM AI GIẢI THÍCH ĐƯỢC' : 'EXPLAINABLE AI EVIDENCE TABLE';
  String get xaiTableSubtitle => isVi
      ? 'Giải trình tính toán rủi ro đa tiêu chí SVPS: PhoBERT, Sắc thái, Từ điển, Tần suất không gian, Tiền sử'
      : 'SVPS multi-criteria risk calculation breakdown: PhoBERT, Sentiment, Dictionary, Frequency, History';
  String get xaiFormulaTitle => isVi ? 'Công thức chuẩn hóa chuẩn hệ thống:' : 'Standard System Risk Formula:';
  String get xaiThresholdLegend => isVi
      ? 'Quy chuẩn ngưỡng phân loại: [0.0 - 0.35): Thấp  |  [0.35 - 0.65): Trung bình  |  [0.65 - 0.80): Cao  |  [0.80 - 1.0]: Khẩn cấp'
      : 'Threshold Classification: [0.0 - 0.35): Low  |  [0.35 - 0.65): Medium  |  [0.65 - 0.80): High  |  [0.80 - 1.0]: Critical';
  String get xaiRecommendationTitle => isVi ? 'Khuyến nghị xử lý tự động từ AI:' : 'AI Automated Recommendation:';
  String get xaiRecommendationDefault => isVi ? 'Cần cử cán bộ phụ trách xác minh và hỗ trợ kịp thời.' : 'Designate responsible staff to verify and provide timely support.';
  String get xaiDetailMetricsTitle => isVi ? 'CHỈ SỐ ĐÁNH GIÁ AI CHI TIẾT' : 'DETAILED AI EVALUATION METRICS';
  String get xaiDetailMetricsSubtitle => isVi
      ? 'Hiển thị giá trị nguyên bản kèm hộp minh chứng đánh giá nguồn gốc dữ liệu'
      : 'Displays raw metric scores alongside source evidence breakdown';
  String get humanInterventionTitle => isVi ? 'CAN THIỆP CÓ CON NGƯỜI GIÁM SÁT' : 'HUMAN SUPERVISED INTERVENTION';
  String get humanInterventionSubtitle => isVi
      ? 'Cán bộ xử lý cập nhật trạng thái hồ sơ và ghi chú nghiệp vụ can thiệp trực tiếp vào CSDL'
      : 'Officers update case status and log intervention notes directly into Database';
  String get lblUpdateStatus => isVi ? 'Cập nhật trạng thái hồ sơ:' : 'Update Case Status:';
  String get lblInterventionNotes => isVi ? 'Ghi chú can thiệp và biên bản xử lý:' : 'Intervention Notes and Records:';
  String get hintInterventionNotes => isVi
      ? 'Nhập ghi chú can thiệp của cán bộ hoặc giáo viên, biên bản hòa giải hoặc hướng xử lý...'
      : 'Enter officer/teacher intervention notes, mediation records or action plans...';
  String get btnSaveStatus => isVi ? 'LƯU CẬP NHẬT TRẠNG THÁI VÀO CSDL' : 'SAVE STATUS UPDATE TO DATABASE';
  String get btnBackToList => isVi ? 'QUAY LẠI DANH SÁCH' : 'BACK TO LIST';
  String get btnPreviousPage => isVi ? 'Trang trước' : 'Previous';
  String get btnNextPage => isVi ? 'Trang sau' : 'Next';
  String pageIndicator(int current, int total) => isVi ? 'Trang $current / $total' : 'Page $current / $total';
  String paginationSummary(int start, int end, int total) => isVi
      ? 'Hiển thị $start - $end trong tổng số $total hồ sơ, 50 dòng mỗi trang'
      : 'Showing $start - $end of $total cases, 50 rows per page';

}

class LanguageSwitcherButton extends StatelessWidget {
  final bool compact;
  final Color? textColor;

  const LanguageSwitcherButton({
    super.key,
    this.compact = false,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLocale>(
      valueListenable: AppLanguage.instance.localeNotifier,
      builder: (context, locale, _) {
        final isVi = locale == AppLocale.vi;

        return InkWell(
          onTap: () => AppLanguage.instance.toggle(),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 6 : 7,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isVi ? '🇻🇳' : '🇬🇧',
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(width: 6),
                Text(
                  isVi ? 'VI' : 'EN',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: textColor ?? const Color(0xFF033877),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.swap_horiz_rounded,
                  size: 14,
                  color: textColor ?? const Color(0xFF64748B),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
