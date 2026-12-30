import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen, window and text scale: no text is cut at that
/// scale that was whole at 1x (WCAG 1.4.4 Resize Text).
///
/// Each test opens the screen twice, at 1x and at the scale.
void testTruncatedText(
  List<ScreenCase> screens, {
  List<double> scales = const [2.0],
  List<TestViewport> viewports = truncatedTextViewports,
}) {
  for (final scale in scales) {
    for (final viewport in viewports) {
      group('${scale}x text, ${viewport.name}', () {
        for (final screen in screens) {
          testWidgets('${screen.name} cuts no text that is whole at 1x', (
            tester,
          ) async {
            setViewport(tester, viewport);
            await expectNoNewTruncation(tester, screen, scale: scale);
          });
        }
      });
    }
  }
}

/// Opens [screen] at 1x and at [scale], and expects no text to be cut only at
/// [scale].
Future<void> expectNoNewTruncation(
  WidgetTester tester,
  ScreenCase screen, {
  double scale = 2,
}) async {
  await openAtScale(tester, screen, 1);
  final cutBefore = truncatedTexts(tester);

  await openAtScale(tester, screen, scale);
  final cutNow = truncatedTexts(tester);

  cutBefore.forEach(cutNow.remove);
  expect(cutNow, isEmpty, reason: 'cut at ${scale}x and not at 1x');
}

/// The texts on screen that do not fit their lines, cut with or without an
/// ellipsis; a text cut in two places is listed twice.
List<String> truncatedTexts(WidgetTester tester) => [
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byElementPredicate(
      (element) =>
          element is RenderObjectElement &&
          element.renderObject is RenderParagraph,
    ),
  ))
    if (paragraph.didExceedMaxLines) paragraph.text.toPlainText(),
];
