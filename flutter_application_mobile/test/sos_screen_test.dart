import 'package:flutter/material.dart';
import 'package:flutter_application_mobile/features/sos/presentation/sos_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'SosScreen omits extra header/red lines and turns big SOS circle into DỪNG when active',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: SosScreen(userId: '1', userName: 'Test Student'),
        ),
      );
      await tester.pump();

      // 3 extra header rows & red instruction line must be gone
      expect(find.text('Bảo vệ SOS Khẩn cấp'), findsNothing);
      expect(find.textContaining('Nhấn nút hoặc lắc điện thoại'), findsNothing);
      expect(find.textContaining('CADEBOT GIỌNG NÓI'), findsNothing);
      expect(find.textContaining('SOS TỰ ĐỘNG'), findsNothing);
      expect(find.text('ẤN NÚT TRONG TRƯỜNG HỢP KHẨN CẤP'), findsNothing);
      expect(find.text('BẤM NÚT ĐỎ ĐỂ HỦY'), findsNothing);

      // Idle big red button shows SOS / KHẨN CẤP
      expect(find.text('SOS'), findsWidgets);
      expect(find.text('KHẨN CẤP'), findsOneWidget);

      // Tap big SOS button -> countdown starts cleanly without red line below
      await tester.tap(find.text('KHẨN CẤP'));
      await tester.pump();
      expect(find.text('5'), findsOneWidget);
      expect(find.text('BẤM ĐỂ HỦY'), findsOneWidget);
      expect(find.text('BẤM NÚT ĐỎ ĐỂ HỦY'), findsNothing);

      // Let 5s countdown finish -> big red circle itself becomes DỪNG, no separate small Dừng button
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('DỪNG'), findsOneWidget);
      expect(find.text('BẤM ĐỂ DỪNG SOS'), findsOneWidget);
      expect(find.text('Dừng'), findsNothing);
      expect(find.text('Đang phát tín hiệu SOS...'), findsNothing);

      // Tap big red DỪNG button -> stops SOS and returns to idle
      await tester.tap(find.text('DỪNG'));
      await tester.pump();
      expect(find.text('KHẨN CẤP'), findsOneWidget);
      expect(find.text('Đã dừng tín hiệu SOS.'), findsOneWidget);
    },
  );
}
