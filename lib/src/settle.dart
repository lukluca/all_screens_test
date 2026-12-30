import 'package:flutter_test/flutter_test.dart';

/// Waits for the animations to end, for 2 seconds at most. Not pumpAndSettle,
/// which fails on a screen with a progress indicator.
Future<void> settle(WidgetTester tester) async {
  var frames = 0;
  do {
    await tester.pump(const Duration(milliseconds: 100));
    frames++;
  } while (tester.binding.hasScheduledFrame && frames < 20);
}
