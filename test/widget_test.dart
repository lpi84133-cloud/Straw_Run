import 'package:flutter_test/flutter_test.dart';

import 'package:strawrungame/main.dart';

void main() {
  testWidgets('App boots into the loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const StrawRunApp());

    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
