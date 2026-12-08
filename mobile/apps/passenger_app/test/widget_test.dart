import 'package:flutter_test/flutter_test.dart';
import 'package:passenger_app/main.dart';

void main() {
  testWidgets('Customer app renders login screen cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const VnDriveZCustomerApp());
    expect(find.text('VnDriveZ Customer'), findsOneWidget);
  });
}
