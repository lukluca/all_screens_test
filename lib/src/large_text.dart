import 'package:all_screens_test/src/layout.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen, window and text scale: nothing overflows, and
/// every focus stop receives a tap (WCAG 1.4.4 Resize Text, 1.4.10 Reflow).
///
/// Text that is cut is reported by `testTruncatedText`.
/// [textField] is the app's text field widget, such as `TextField`.
void testLargeText(
  List<ScreenCase> screens, {
  required Type textField,
  List<double> scales = const [1.5, 2.0],
  List<TestViewport> viewports = largeTextViewports,
}) {
  for (final scale in scales) {
    for (final viewport in viewports) {
      group('${scale}x text, ${viewport.name}', () {
        for (final screen in screens) {
          testWidgets('${screen.name} lays out without overflow and every '
              'control is reachable', (tester) async {
            setViewport(tester, viewport);
            setTextScale(tester, scale);
            await screen.open(tester);
            await expectLaidOut(tester, screen, textField: textField);
          });
        }
      });
    }
  }
}
