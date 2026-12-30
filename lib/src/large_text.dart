import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/layout.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen, window and text scale: nothing overflows, and
/// every focus stop receives a tap (WCAG 1.4.4 Resize Text, 1.4.10 Reflow).
///
/// Text that is cut is reported by `testTruncatedText`.
/// [textFields] are the types of the app's text fields, such as `{TextField}`.
void testLargeText(
  List<ScreenCase> screens, {
  required Set<Type> textFields,
  List<double> scales = const [1.5, 2.0],
  List<TestViewport> viewports = largeTextViewports,
}) {
  for (final scale in scales) {
    group('${scale}x text,', () {
      testEachScreen(
        screens,
        'lays out without overflow and every control is reachable',
        viewports: viewports,
        textScale: scale,
        check: (tester, screen) =>
            expectLaidOut(tester, screen, textFields: textFields),
      );
    });
  }
}
