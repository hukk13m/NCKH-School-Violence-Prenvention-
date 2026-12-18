import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_mobile/main.dart';

void main() {
  testWidgets(
    'teacher switch changes the active portal without losing auth shell',
    (tester) async {
      await tester.pumpWidget(const MyApp());
      expect(find.text('Cổng sinh viên'), findsOneWidget);

      final switchFinder = find.text('Chuyển sang Giảng viên');
      await tester.ensureVisible(switchFinder);
      await tester.tap(switchFinder);
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Cổng giảng viên'), findsOneWidget);
      expect(find.text('Chào mừng trở lại'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile splash animates UEL logo up and reveals login sheet when Get Started is tapped',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MyApp());
      await tester.pump();

      expect(find.text('TRƯỜNG ĐẠI HỌC KINH TẾ - LUẬT'), findsOneWidget);
      expect(find.text('Bắt đầu'), findsOneWidget);

      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();

      expect(find.text('Chào mừng trở lại'), findsOneWidget);
      expect(find.text('Cổng sinh viên'), findsOneWidget);
    },
  );
}
