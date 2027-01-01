import 'dart:ui' as ui;

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen, window and text scale: no text is cut at that
/// scale that was whole at 1x (WCAG 1.4.4 Resize Text).
///
/// A text is cut when it has more lines than it may have, or when it needs more
/// height or width than its box has. Blank space above and below the letters
/// does not count as height. A text hidden with an opacity of 0 or with a
/// `Visibility` is left out.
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
  await readTexts(tester, visibleParagraphs, (element) async {
    final paragraph = element.renderObject! as RenderParagraph;
    if (await _isCut(tester, paragraph)) {
      cut.add(paragraph.text.toPlainText());
    }
  });
  return cut;
}

/// The visible texts on screen that do not fit their lines or their box, cut
/// with or without an ellipsis; a text cut in two places is listed twice.
///
/// A text with [TextOverflow.visible] is drawn outside its box, so only its
/// lines count.
///
/// It does not scroll: a lazy list, such as a `ListView`, has only the texts
/// near the window.
Future<List<String>> truncatedTexts(WidgetTester tester) async => [
  for (final paragraph
      in tester.renderObjectList<RenderParagraph>(visibleParagraphs).toList())
    if (await _isCut(tester, paragraph)) paragraph.text.toPlainText(),
];

/// How many logical pixels a text may go over its box: less than this is a
/// rounding error, or space around the letters.
const double _tolerance = 1;

/// How many logical pixels of its letters a text may lose: less than this is
/// their soft edge, or the curve of a letter that goes below the others.
const double _inkTolerance = 0.5;

Future<bool> _isCut(WidgetTester tester, RenderParagraph paragraph) async {
  if (paragraph.text.toPlainText().trim().isEmpty) {
    return false;
  }
  if (paragraph.didExceedMaxLines) {
    return true;
  }
  if (paragraph.overflow == TextOverflow.visible) {
    return false;
  }
  final needed = paragraph.textSize;
  final box = paragraph.size;
  if (needed.width > box.width + _tolerance) {
    return true;
  }
  if (needed.height <= box.height + _tolerance) {
    return false;
  }
  // A text that fades does so inside its box, over its letters.
  return paragraph.overflow == TextOverflow.fade ||
      _losesWidget(paragraph) ||
      await _losesInk(tester, paragraph);
}

/// Whether a widget inside the text, of a `WidgetSpan`, goes below its box.
bool _losesWidget(RenderParagraph paragraph) {
  var loses = false;
  paragraph.visitChildren((child) {
    final top = (child.parentData! as TextParentData).offset?.dy ?? 0;
    final bottom = top + (child as RenderBox).size.height;
    loses = loses || bottom > paragraph.size.height + _tolerance;
  });
  return loses;
}

/// Whether anything of the text itself is drawn below its box.
///
/// The height of a line includes blank space, which depends on the font and on
/// the line height: only the pixels tell it from the letters.
Future<bool> _losesInk(WidgetTester tester, RenderParagraph paragraph) async {
  final top = paragraph.size.height + _inkTolerance;
  final lost = Size(paragraph.size.width, paragraph.textSize.height - top);
  if (lost.isEmpty) {
    return false;
  }
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(_zoom)
    ..translate(0, -top);
  // Painted apart from the screen, where the box clips it.
  paragraph.paint(_TextOnlyContext(_UnclippedCanvas(canvas)), Offset.zero);
  final picture = recorder.endRecording();
  final pixels = await tester.binding.runAsync(() async {
    final image = await picture.toImage(
      (lost.width * _zoom).ceil(),
      (lost.height * _zoom).ceil(),
    );
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  picture.dispose();
  for (var alpha = 3; alpha < pixels!.lengthInBytes; alpha += 4) {
    if (pixels.getUint8(alpha) != 0) {
      return true;
    }
  }
  return false;
}

/// How many pixels a logical pixel is drawn with, to place the edge of the box
/// well even at a fraction of a pixel.
const double _zoom = 2;

/// Passes on to a canvas the text drawn on this one, and nothing else: no clip.
class _UnclippedCanvas extends TestRecordingCanvas {
  _UnclippedCanvas(this._canvas);

  final Canvas _canvas;

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) =>
      _canvas.drawParagraph(paragraph, offset);
}

/// Leaves out the widgets inside a text.
class _TextOnlyContext extends TestRecordingPaintingContext {
  _TextOnlyContext(super.canvas);

  @override
  void paintChild(RenderObject child, Offset offset) {}
}
