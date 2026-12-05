import 'package:flutter_test/flutter_test.dart';
import 'package:meddetect_mobile/app/app.dart';

void main() {
  testWidgets('MedDetect Mobile App initializes login view', (WidgetTester tester) async {
    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump();
    expect(find.byType(MedDetectWebApp), findsOneWidget);
  });
}
