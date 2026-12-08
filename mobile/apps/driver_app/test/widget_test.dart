import 'package:flutter_test/flutter_test.dart';
import 'package:driver_app/main.dart';

void main() {
  testWidgets('Driver app renders login screen cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const VnDriveZDriverApp());
    expect(find.text('VnDriveZ Driver'), findsOneWidget);
  });
}
