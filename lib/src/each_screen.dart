import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test called [description] per screen and window, which opens
/// the screen in the window and runs [check].
///
/// A [textScale] sets the system text scale first. With [open] false the screen
/// is not opened, for a [check] that opens it itself.
void testEachScreen(
  List<ScreenCase> screens,
  String description, {
  required List<TestViewport> viewports,
  required Future<void> Function(WidgetTester tester, ScreenCase screen) check,
  double? textScale,
  bool open = true,
}) {
  for (final viewport in viewports) {
    for (final screen in screens) {
      testWidgets('${viewport.name}: ${screen.name} $description', (
        tester,
      ) async {
        setViewport(tester, viewport);
        if (textScale != null) {
          setTextScale(tester, textScale);
        }
        if (open) {
          await screen.open(tester);
        }
        await check(tester, screen);
      });
    }
  }
}
