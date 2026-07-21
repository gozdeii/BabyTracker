import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:baby_tracker/main.dart';

void main() {
  testWidgets('BabyTrackerApp renders dashboard successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: BabyTrackerApp(),
      ),
    );

    // Verify that the title text is displayed.
    expect(find.text('BabyTracker'), findsOneWidget);
    expect(find.text('Günlük Takip Modülleri'), findsOneWidget);
  });
}
