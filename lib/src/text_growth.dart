import 'dart:math';

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:all_screens_test/src/widget_types.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every text grows with the size the
/// user chose, up to [scale], and none disappears (WCAG 1.4.4 Resize Text).
///
/// The value of a text field counts as a text, if the screen opens with the
/// field filled.
///
/// The texts in [mayDisappear] may be missing at [scale], such as a label with
/// a shorter version. Each one is a whole text, as shown at 1x.
///
/// The texts inside a widget whose type is one of [mayStopGrowing] may grow
/// less than that, or not at all, but not disappear. Material limits the title
/// of an `AppBar` and the labels of a `NavigationBar`: an app that accepts it
/// gives `{AppBar, NavigationBar}`. Types are matched exactly, not by a
/// supertype.
///
/// Each test opens the screen at 1x and at [scale], and once more at 1x when a
/// text is missing.
void testTextGrowth(
  List<ScreenCase> screens, {
  double scale = 2,
  Set<String> mayDisappear = const {},
  Set<Type> mayStopGrowing = const {},
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'has no text that ignores the ${scale}x size or disappears',
  viewports: viewports,
  open: false,
  check: (tester, screen) => expectTextGrows(
    tester,
    screen,
    scale: scale,
    mayDisappear: mayDisappear,
    mayStopGrowing: mayStopGrowing,
  ),
);

/// Opens [screen] at 1x and at [scale], and expects every text at 1x to be
/// there at [scale] too, [scale] times larger, scrolling through the page to
/// reach them all.
///
/// The texts inside a widget whose type is one of [mayStopGrowing] must be
/// there at [scale], but may be of any size.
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
  Set<Type> mayStopGrowing = const {},
}) async {
  await openAtScale(tester, screen, 1);
  final before = await _readTexts(tester, mayStopGrowing);
  await openAtScale(tester, screen, scale);
  final after = await _readTexts(tester, mayStopGrowing);

  var missing = <String>{};
  if (after.whole) {
    missing = before.texts.toSet()
      ..removeAll(after.texts)
      ..removeAll(mayDisappear);
  }
  if (missing.isNotEmpty) {
    await openAtScale(tester, screen, 1);
    final again = await _readTexts(tester, mayStopGrowing);
    missing.retainAll(again.texts);
  }

  final stuck = [
    for (final MapEntry(key: text, value: sizes) in before.sizes.entries)
      if (after.sizes[text] case final larger?)
        for (var i = 0; i < min(sizes.length, larger.length); i++)
          if (larger[i] < sizes[i] * scale * 0.99)
            _growth(text, sizes[i], larger[i], scale),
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

/// Every text on the page, the drawn font sizes of each one that is not inside
/// a widget of type [mayStopGrowing], smallest first, and whether the whole
/// page was read.
Future<({Set<String> texts, Map<String, List<double>> sizes, bool whole})>
_readTexts(WidgetTester tester, Set<Type> mayStopGrowing) async {
  final texts = <String>{};
  final sizes = <String, List<double>>{};
  final whole = await readTexts(tester, visibleTexts, (element) {
    final box = element.renderObject! as RenderBox;
    final text = textOf(box)?.toPlainText() ?? '';
    if (text.trim().isEmpty) {
      return;
    }
    texts.add(text);
    if (!isInsideType(element, mayStopGrowing)) {
      sizes.putIfAbsent(text, () => []).add(_fontSize(box));
    }
  });
  for (final list in sizes.values) {
    list.sort();
  }
  return (texts: texts, sizes: sizes, whole: whole);
}

/// The font size on screen, after the text scale and the parent transforms.
double _fontSize(RenderBox box) {
  final text = textOf(box);
  double? size;
  text?.visitChildren((span) {
    size ??= span.style?.fontSize;
    return size == null;
  });
  // A span with no text of its own is not visited, but its children have its
  // size.
  size ??= text?.style?.fontSize ?? kDefaultFontSize;
  final scaler = switch (box) {
    RenderParagraph(:final textScaler) => textScaler,
    RenderEditable(:final textScaler) => textScaler,
    _ => TextScaler.noScaling,
  };
  return scaler.scale(size!) * _drawnScale(box);
}

/// How much the parents of [box], such as a `FittedBox`, scale it. When
/// width and height are scaled differently, the smaller of the two.
double _drawnScale(RenderBox box) {
  final transform = box.getTransformTo(null);
  return min(
    transform.getColumn(0).xyz.length,
    transform.getColumn(1).xyz.length,
  );
}
