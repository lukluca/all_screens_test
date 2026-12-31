import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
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
    group('${scale}x text,', () {
      testEachScreen(
        screens,
        'cuts no text that is whole at 1x',
        viewports: viewports,
        open: false,
        check: (tester, screen) =>
            expectNoNewTruncation(tester, screen, scale: scale),
      );
    });
  }
}

/// Opens [screen] at 1x and at [scale], and expects no text to be cut only at
/// [scale], scrolling through the page to reach them all.
Future<void> expectNoNewTruncation(
  WidgetTester tester,
  ScreenCase screen, {
  double scale = 2,
}) async {
  await openAtScale(tester, screen, 1);
  final cutBefore = await _truncatedOnPage(tester);

  await openAtScale(tester, screen, scale);
  final cutNow = await _truncatedOnPage(tester);

  cutBefore.forEach(cutNow.remove);
  expect(cutNow, isEmpty, reason: 'cut at ${scale}x and not at 1x');
}

/// The texts of the whole page that [truncatedTexts] lists.
Future<List<String>> _truncatedOnPage(WidgetTester tester) async {
  final cut = <String>[];
  await readParagraphs(tester, allParagraphs, (_, paragraph) {
    if (paragraph.didExceedMaxLines) {
      cut.add(paragraph.text.toPlainText());
    }
  });
  return cut;
}

/// The texts on screen that do not fit their lines, cut with or without an
/// ellipsis; a text cut in two places is listed twice.
///
/// It does not scroll: a lazy list, such as a `ListView`, has only the texts
/// near the window.
List<String> truncatedTexts(WidgetTester tester) => [
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    allParagraphs,
  ))
    if (paragraph.didExceedMaxLines) paragraph.text.toPlainText(),
];
