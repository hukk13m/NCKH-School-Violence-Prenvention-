import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_mobile/main.dart';

void main() {
  testWidgets('renders the authentication experience', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Chào mừng trở lại'), findsOneWidget);
  });
}
