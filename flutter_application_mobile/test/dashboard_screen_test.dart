import 'package:flutter/material.dart';
import 'package:flutter_application_mobile/features/dashboard/presentation/dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Mobile Dashboard renders vertical keyword news, updated Account dialog, and 4 report filters',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
      await tester.pump();

      // Home header, CTA, 3 utilities, and keyword-grouped vertical news
      expect(find.text('Người dùng UEL'), findsOneWidget);
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
      expect(find.text('Bảo vệ nền CadeBot SOS'), findsNothing);
      expect(find.text('Tạo tin báo'), findsOneWidget);
      expect(find.text('Tiện ích tra cứu'), findsOneWidget);
      expect(find.text('Tư vấn\ntâm lý'), findsOneWidget);
      expect(find.text('Khu vực\nan toàn'), findsOneWidget);
      expect(find.text('Cẩm nang\nkỹ năng'), findsOneWidget);
      expect(find.text('Chuyên mục an toàn học đường'), findsOneWidget);
      expect(find.text('Bạo lực học đường'), findsWidgets);
      expect(find.text('An toàn mạng & Lừa đảo'), findsWidgets);

      // 5-tab footer with centered SOS button
      expect(find.text('Trang chủ'), findsOneWidget);
      expect(find.text('Tin báo'), findsOneWidget);
      expect(find.text('SOS'), findsOneWidget);
      expect(find.text('Thông báo'), findsOneWidget);
      expect(find.text('Tài khoản'), findsOneWidget);

      // Switch to Reports tab and verify 4 report filter tabs
      await tester.tap(find.text('Tin báo'));
      await tester.pumpAndSettle();
      expect(find.text('Tất cả (0)'), findsOneWidget);
      expect(find.text('Đã gửi (0)'), findsOneWidget);
      expect(find.text('Đã xử lý (0)'), findsOneWidget);
      expect(find.text('Tin SOS (0)'), findsOneWidget);

      // Switch to Account tab and verify profile edit dialog has no quick-switch or old subtitle
      await tester.tap(find.text('Tài khoản'));
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản & Hồ sơ'), findsOneWidget);
      await tester.tap(find.text('Chỉnh sửa'));
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản & Hồ sơ cá nhân'), findsOneWidget);
      expect(
        find.text('Điều chỉnh thông tin Profile hoặc chuyển tài khoản'),
        findsNothing,
      );
      expect(find.text('Chọn / Chuyển tài khoản nhanh'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Đăng xuất'), 200);
      expect(find.text('Đăng xuất'), findsOneWidget);

      // Switch back to Home and open Create Report screen
      await tester.tap(find.text('Trang chủ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạo tin báo'));
      await tester.pumpAndSettle();

      expect(find.text('Ghi âm'), findsOneWidget);
      expect(find.text('Chụp ảnh'), findsOneWidget);
      expect(find.text('Quay video'), findsOneWidget);
      expect(find.text('Tải file lên'), findsOneWidget);
      expect(find.text('Phân loại vụ việc'), findsOneWidget);
      expect(find.text('Chưa rõ / để cán bộ phân loại'), findsOneWidget);
      expect(find.text('Người liên quan (không bắt buộc)'), findsOneWidget);
      await tester.ensureVisible(find.text('Gửi báo cáo'));
      await tester.pumpAndSettle();
      expect(find.text('Gửi phản ánh ẩn danh'), findsOneWidget);
      expect(find.text('Gửi báo cáo'), findsOneWidget);
    },
  );
}
