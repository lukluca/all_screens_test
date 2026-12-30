import 'dart:math';

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every text grows with the size the
/// user chose, up to [scale] (WCAG 1.4.4 Resize Text).
///
/// Each test opens the screen twice, at 1x and at [scale].
void testTextGrowth(
  List<ScreenCase> screens, {
  double scale = 2,
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'has no text that ignores the ${scale}x size',
  viewports: viewports,
  open: false,
  check: (tester, screen) => expectTextGrows(tester, screen, scale: scale),
);

/// Opens [screen] at 1x and at [scale], and expects every text on both to be
/// [scale] times larger, scrolling through the page to reach them all. A text
/// on only one of the two is not compared.
Future<void> expectTextGrows(
  WidgetTester tester,
  ScreenCase screen, {
  double scale = 2,
}) async {
  await openAtScale(tester, screen, 1);
  final before = await _fontSizes(tester);
  await openAtScale(tester, screen, scale);
  final after = await _fontSizes(tester);

  final stuck = [
    for (final MapEntry(key: text, value: sizes) in before.entries)
      for (var i = 0; i < min(sizes.length, after[text]?.length ?? 0); i++)
        if (after[text]![i] < sizes[i] * scale * 0.99)
          _growth(text, sizes[i], after[text]![i], scale),
  ];
  expect(stuck, isEmpty, reason: 'texts that do not grow to ${scale}x');
}

String _growth(String text, double before, double after, double scale) =>
    '"$text": ${before.toStringAsFixed(1)} at 1x, '
    '${after.toStringAsFixed(1)} at ${scale}x';

/// The drawn font sizes of each text on the page, smallest first.
Future<Map<String, List<double>>> _fontSizes(WidgetTester tester) async {
  final sizes = <String, List<double>>{};
  await readParagraphs(tester, visibleParagraphs, (paragraph) {
    final text = paragraph.text.toPlainText();
    if (text.trim().isNotEmpty) {
      sizes.putIfAbsent(text, () => []).add(_fontSize(paragraph));
    }
  });
  for (final list in sizes.values) {
    list.sort();
  }
  return sizes;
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
