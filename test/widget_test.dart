import 'package:flutter_test/flutter_test.dart';
import 'package:my_file_manager/main.dart';

void main() {
  testWidgets('MyFileManagerApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const MyFileManagerApp());
    expect(find.text('My File Manager'), findsOneWidget);
  });
}
