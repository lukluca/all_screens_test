import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test called [description] per screen and window, which opens
/// the screen in the window and runs [check].
void testEachScreen(
  List<ScreenCase> screens,
  String description, {
  required List<TestViewport> viewports,
  required Future<void> Function(WidgetTester tester, ScreenCase screen) check,
}) {
  for (final viewport in viewports) {
    for (final screen in screens) {
      testWidgets('${viewport.name}: ${screen.name} $description', (
        tester,
      ) async {
        setViewport(tester, viewport);
        await screen.open(tester);
        await check(tester, screen);
      });
    }
  }
}
