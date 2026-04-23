import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_me/main.dart';

void main() {
  testWidgets('HydrateMe smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const HydrateMeApp());

    // Verify that our app starts and shows the title.
    expect(find.text('HydrateMe 💧'), findsOneWidget);
  });
}
