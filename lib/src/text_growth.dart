import 'dart:math';

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every text grows with the size the
/// user chose, up to [scale], and none disappears (WCAG 1.4.4 Resize Text).
///
/// The texts in [mayDisappear] may be missing at [scale], such as a label with
/// a shorter version. Each one is a whole text, as shown at 1x.
///
/// Each test opens the screen at 1x and at [scale], and once more at 1x when a
/// text is missing.
void testTextGrowth(
  List<ScreenCase> screens, {
  double scale = 2,
  Set<String> mayDisappear = const {},
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'has no text that ignores the ${scale}x size or disappears',
  viewports: viewports,
  open: false,
  check: (tester, screen) =>
      expectTextGrows(tester, screen, scale: scale, mayDisappear: mayDisappear),
);

/// Opens [screen] at 1x and at [scale], and expects every text at 1x to be
/// there at [scale] too, [scale] times larger, scrolling through the page to
/// reach them all.
///
/// These may be missing at [scale]:
/// - the texts in [mayDisappear], each a whole text as shown at 1x;
/// - a text shown fewer times than at 1x, but at least once;
/// - a text that changes on its own, such as a time: when a text is missing,
///   the screen is opened at 1x once more, and the text must be there again;
/// - any text, when the page is too long at [scale] to be read to its end.
Future<void> expectTextGrows(
  WidgetTester tester,
  ScreenCase screen, {
  double scale = 2,
  Set<String> mayDisappear = const {},
}) async {
  await openAtScale(tester, screen, 1);
  final (sizes: before, whole: _) = await _fontSizes(tester);
  await openAtScale(tester, screen, scale);
  final (sizes: after, :whole) = await _fontSizes(tester);

  var missing = <String>{};
  if (whole) {
    missing = before.keys.toSet()
      ..removeAll(after.keys)
      ..removeAll(mayDisappear);
  }
  if (missing.isNotEmpty) {
    await openAtScale(tester, screen, 1);
    final (sizes: again, whole: _) = await _fontSizes(tester);
    missing.retainAll(again.keys);
  }

  final stuck = [
    for (final MapEntry(key: text, value: sizes) in before.entries)
      for (var i = 0; i < min(sizes.length, after[text]?.length ?? 0); i++)
        if (after[text]![i] < sizes[i] * scale * 0.99)
          _growth(text, sizes[i], after[text]![i], scale),
  ];
  final gone = [for (final text in missing) '"$text": missing at ${scale}x'];
  expect(
    [...stuck, ...gone],
    isEmpty,
    reason: 'texts that do not grow to ${scale}x, or disappear',
  );
}

String _growth(String text, double before, double after, double scale) =>
    '"$text": ${before.toStringAsFixed(1)} at 1x, '
    '${after.toStringAsFixed(1)} at ${scale}x';

/// The drawn font sizes of each text on the page, smallest first, and whether
/// the whole page was read.
Future<({Map<String, List<double>> sizes, bool whole})> _fontSizes(
  WidgetTester tester,
) async {
  final sizes = <String, List<double>>{};
  final whole = await readParagraphs(tester, visibleParagraphs, (paragraph) {
    final text = paragraph.text.toPlainText();
    if (text.trim().isNotEmpty) {
      sizes.putIfAbsent(text, () => []).add(_fontSize(paragraph));
    }
  });
  for (final list in sizes.values) {
    list.sort();
  }
  return (sizes: sizes, whole: whole);
}

/// The font size on screen, after the text scale and the parent transforms.
double _fontSize(RenderParagraph paragraph) {
  double? size;
  paragraph.text.visitChildren((span) {
    size ??= span.style?.fontSize;
    return size == null;
  });
  return paragraph.textScaler.scale(size ?? kDefaultFontSize) *
      _drawnScale(paragraph);
}

/// How much the parents of [paragraph], such as a `FittedBox`, scale it. When
/// width and height are scaled differently, the smaller of the two.
double _drawnScale(RenderParagraph paragraph) {
  final transform = paragraph.getTransformTo(null);
  return min(
    transform.getColumn(0).xyz.length,
    transform.getColumn(1).xyz.length,
  );
}
