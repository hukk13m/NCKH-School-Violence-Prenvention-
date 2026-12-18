import '../../features/auth/domain/auth_models.dart';

class AppDashboardStrings {
  const AppDashboardStrings(this.locale);
  final AppLocale locale;

  bool get isEn => locale == AppLocale.en;

  // Header & Navigation
  String get supportCenter =>
      isEn ? 'UEL Support Center' : 'Trung tâm Hỗ trợ UEL';
  String get homeTab => isEn ? 'Home' : 'Trang chủ';
  String get reportsTab => isEn ? 'Reports' : 'Tin báo';
  String get reportTab => isEn ? 'Report' : 'Báo cáo';
  String get sosTab => isEn ? 'Emergency SOS' : 'SOS Khẩn cấp';
  String get sosShortLabel => 'SOS';
  String get historyTab => isEn ? 'History' : 'Lịch sử';
  String get notificationsTab => isEn ? 'Alerts' : 'Thông báo';
  String get accountTab => isEn ? 'Account' : 'Tài khoản';
  String get notificationsTooltip => isEn ? 'Notifications' : 'Thông báo';

  // Home & Utilities
  String get createReportCta => isEn ? 'Create Report' : 'Tạo tin báo';
  String get utilitiesTitle =>
      isEn ? 'Quick Utilities' : 'Tiện ích tra cứu';
  String get counselingUtility =>
      isEn ? 'Psychological\nCounseling' : 'Tư vấn\ntâm lý';
  String get safeZonesUtility =>
      isEn ? 'Safe\nZones' : 'Khu vực\nan toàn';
  String get handbookUtility =>
      isEn ? 'Safety\nHandbook' : 'Cẩm nang\nkỹ năng';
  String get schoolNewsTitle =>
      isEn ? 'School Safety News' : 'Chuyên mục an toàn học đường';
  String get seeAll => isEn ? 'See all' : 'Xem tất cả';
  String get settingsTitle => isEn ? 'General Settings' : 'Cài đặt chung';
  String get accountTitle =>
      isEn ? 'Account & Profile' : 'Tài khoản & Hồ sơ';

  // Incident Form
  String get createReportTitle =>
      isEn ? 'Report Violence / Violation' : 'Tạo Báo cáo Bạo lực / Vi phạm';
  String get incidentTypeLabel =>
      isEn ? 'Violation Type' : 'Loại hình vi phạm';
  String get priorityLabel => isEn ? 'Priority Level' : 'Mức độ ưu tiên';
  String get locationSectionTitle =>
      isEn ? 'Location / Place' : 'Vị trí / Địa điểm';
  String get locationLabel =>
      isEn ? 'Location / Address' : 'Địa điểm / Vị trí';
  String get locationHint => isEn
      ? 'Enter address or tap the pin icon to pick on map...'
      : 'Nhập hoặc bấm biểu tượng vị trí để chọn trên bản đồ...';
  String get reportContentTitle =>
      isEn ? 'Report Details' : 'Nội dung báo cáo';
  String get listeningBadge => isEn ? 'Listening...' : 'Đang nghe...';
  String get descriptionLabel =>
      isEn ? 'Detailed Description' : 'Mô tả chi tiết sự việc';
  String get descriptionHint => isEn
      ? 'Describe what happened, time, place... Or tap [Mic] below to dictate'
      : 'Mô tả sự việc, thời gian, địa điểm... Hoặc bấm icon [Micro] ở góc dưới để nói nhập văn bản';
  String get attachEvidence => isEn
      ? 'Attach Evidence (Image/Audio)'
      : 'Đính kèm Bằng chứng (Ảnh/Ghi âm)';
  String get uploadedFilesTitle =>
      isEn ? 'Attached Files' : 'Các file đã tải lên';
  String get submitReport => isEn ? 'Submit Report' : 'Gửi báo cáo';
  String get submitting => isEn ? 'Submitting...' : 'Đang gửi...';

  // Media Cards
  String get recordVoice => isEn ? 'Record Voice' : 'Ghi âm';
  String get stopRecording => isEn ? 'Stop Recording' : 'Dừng ghi âm';
  String get takePhoto => isEn ? 'Take Photo' : 'Chụp ảnh';
  String get recordVideo => isEn ? 'Record Video' : 'Quay video';
  String get uploadFile => isEn ? 'Upload File' : 'Tải file lên';

  // History & AI Risk
  String get historyTitle =>
      isEn ? 'Submitted Report History' : 'Lịch sử báo cáo';
  String get noHistory => isEn
      ? 'You have not submitted any reports yet.'
      : 'Bạn chưa có tin báo nào.';
  String get refreshTooltip => isEn ? 'Refresh' : 'Làm mới';
  String get acousticAlertBadge =>
      isEn ? 'Loud Scream / Distress Audio' : 'Cảnh báo tiếng la hét';
  String get manualReviewBadge =>
      isEn ? 'Needs Visual Review' : 'Cần xem trực tiếp';

  // SOS Screen Strings
  String get sosHeaderTitle =>
      isEn ? 'Emergency SOS Defense' : 'Bảo vệ SOS Khẩn cấp';
  String get sosSubHeader => isEn
      ? 'Press button or shake phone 6 times (Works when app is closed)'
      : 'Nhấn nút hoặc lắc điện thoại 6 lần (Tự động bật khi tắt app)';
  String get triggerSosButton =>
      isEn ? 'TRIGGER EMERGENCY SOS' : 'KÍCH HOẠT SOS KHẨN CẤP';
  String get alarmOn => isEn ? 'SIREN ALARM: ON' : 'CÒI BÁO ĐỘNG: ĐANG BẬT';
  String get alarmOff => isEn ? 'SIREN ALARM: OFF' : 'CÒI BÁO ĐỘNG: TẮT';
  String get voiceListeningOn => isEn
      ? 'CADEBOT VOICE LISTENING (>= 0.95): ACTIVE'
      : 'CADEBOT GIỌNG NÓI (Độ khớp >= 0.95): ĐANG BẬT';
  String get shakeListeningOn => isEn
      ? 'BACKGROUND SHAKE (6x, 3.5s): ACTIVE'
      : 'CẢM BIẾN LẮC 6 LẦN (3,5 giây): ĐANG BẬT';
  String get emergencyContacts =>
      isEn ? 'Emergency Contacts' : 'Danh bạ Khẩn cấp';
  String get callSecurity =>
      isEn ? 'Call Campus Security' : 'Gọi Bảo vệ Trường';
  String get callHotline => isEn ? 'Call UEL Hotline' : 'Gọi Hotline UEL';
  String get callPolice => isEn ? 'Call Emergency Police (113)' : 'Gọi Công an 113';

  // Success / Error messages
  String get reportSubmittedSuccess => isEn
      ? 'Report submitted successfully!'
      : 'Đã gửi báo cáo thành công!';
  String get reportSubmitFailed => isEn
      ? 'Failed to submit report. Please check server connection.'
      : 'Gửi báo cáo thất bại. Vui lòng kiểm tra kết nối.';

  // Anonymous reporting & tracking
  String get anonymousToggleTitle =>
      isEn ? 'Submit Anonymously' : 'Gửi phản ánh ẩn danh';
  String get anonymousToggleSubtitle => isEn
      ? 'Hide your identity and receive a tracking code'
      : 'Ẩn thông tin cá nhân, nhận mã theo dõi tiến độ xử lý';
  String get trackCodeHint => isEn
      ? 'Enter anonymous tracking code (e.g. ANON-...)'
      : 'Nhập mã theo dõi ẩn danh (vd: ANON-...)';
  String get trackCodeBtn => isEn ? 'Track' : 'Tra cứu';
  String get notificationsEmpty =>
      isEn ? 'No notifications yet.' : 'Chưa có thông báo mới.';
}
