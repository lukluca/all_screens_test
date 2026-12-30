import 'dart:math';
import 'dart:ui' as ui;

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/found_somewhere.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: while each text field has focus,
/// its label, its value and its other texts have a contrast of at least
/// [minimumRatio] (WCAG 1.4.3 Contrast), read-only fields included.
///
/// The colours are those the screens open with: an app with several themes
/// calls this once per theme, inside a `group`. [textField] is the app's text
/// field widget, such as `TextField`. One more test fails when no screen has
/// it.
void testFocusedFieldContrast(
  List<ScreenCase> screens, {
  required Type textField,
  double minimumRatio = 4.5,
  List<TestViewport> viewports = const [phonePortrait],
}) {
  testEachScreen(
    screens,
    'has readable labels in its focused fields',
    viewports: viewports,
    check: (tester, _) => expectFocusedFieldContrast(
      tester,
      find.byType(textField),
      minimumRatio: minimumRatio,
    ),
  );
  testFoundSomewhere(
    screens,
    description: '$textField',
    finder: () => find.byType(textField),
    viewports: viewports,
  );
}

/// Gives focus to each of [fields], and expects its texts to have a contrast
/// of at least [minimumRatio], scrolling through the page to reach them all. A
/// field that cannot take focus, or that is behind a dialog, is skipped.
Future<void> expectFocusedFieldContrast(
  WidgetTester tester,
  Finder fields, {
  double minimumRatio = 4.5,
}) async {
  final checked = Set<Element>.identity();
  await scrollThrough(tester, () async {
    for (var i = 0; i < fields.evaluate().length; i++) {
      final field = fields.evaluate().elementAt(i);
      if (checked.add(field)) {
        // Focus scrolls to the field, and a lazy list then drops others.
        await keepingScroll(
          tester,
          field,
          () => _expectFieldContrast(
            tester,
            find.byElementPredicate((element) => element == field),
            minimumRatio,
            'the focused field $i',
          ),
        );
      }
    }
  });
}

Future<void> _expectFieldContrast(
  WidgetTester tester,
  Finder field,
  double minimumRatio,
  String name,
) async {
  final editable = tester.widget<EditableText>(
    find.descendant(of: field, matching: find.byType(EditableText)),
  );
  editable.focusNode.requestFocus();
  await _pumpAnimations(tester);
  if (!editable.focusNode.hasFocus) {
    return;
  }
  await tester.ensureVisible(field);
  await _pumpAnimations(tester);
  if (field.hitTestable().evaluate().isEmpty) {
    return;
  }
  final texts = find.descendant(of: field, matching: visibleParagraphs);
  for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
    final text = paragraph.text.toPlainText();
    if (text.trim().isEmpty) {
      continue;
    }
    expect(
      await renderedContrast(tester, paragraph),
      greaterThanOrEqualTo(minimumRatio),
      reason: 'the contrast of "$text" in $name',
    );
  }
  final value = tester
      .state<EditableTextState>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .renderEditable;
  final text = value.text?.toPlainText() ?? '';
  if (text.trim().isEmpty) {
    return;
  }
  expect(
    await _valueContrast(tester, value),
    greaterThanOrEqualTo(minimumRatio),
    reason: 'the contrast of "$text" in $name',
  );
}

/// Lets the label float and the page scroll to the field.
///
/// Not pumpAndSettle: a progress indicator on the page never settles.
Future<void> _pumpAnimations(WidgetTester tester) async {
  await tester.pump();
  // Twice: scrolling to the field starts at the end of the first frame.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// The contrast of the value [editable] draws, read without its cursor and its
/// selection: both can cover more pixels than the letters.
Future<double> _valueContrast(
  WidgetTester tester,
  RenderEditable editable,
) async {
  final (showCursor, selectionColor) = (
    editable.showCursor,
    editable.selectionColor,
  );
  final hidden = ValueNotifier(false);
  editable
    ..showCursor = hidden
    ..selectionColor = null;
  await tester.pump();
  try {
    final letters = editable
        .getBoxesForSelection(
          TextSelection(
            baseOffset: 0,
            extentOffset: editable.text!.toPlainText().length,
          ),
        )
        .map((box) => box.toRect())
        .reduce((all, box) => all.expandToInclude(box));
    // A value longer than its field is scrolled, and only partly drawn.
    final visible = letters.intersect(Offset.zero & editable.size);
    // Only the sides get a margin: the line under a field can be right below
    // its value.
    return await _contrastIn(
      tester,
      editable,
      Rect.fromLTRB(
        visible.left - _margin,
        visible.top,
        visible.right + _margin,
        visible.bottom,
      ),
    );
  } finally {
    editable
      ..showCursor = showCursor
      ..selectionColor = selectionColor;
    hidden.dispose();
    await tester.pump();
  }
}

/// The contrast ratio between the two most frequent colours drawn where [box]
/// is: the background's and the text's. What is outside the window is left out.
Future<double> renderedContrast(WidgetTester tester, RenderBox box) =>
    _contrastIn(tester, box, (Offset.zero & box.size).inflate(_margin));

/// The contrast ratio in [area], in the coordinates of [box].
Future<double> _contrastIn(
  WidgetTester tester,
  RenderBox box,
  Rect area,
) async {
  final view = tester.binding.renderViews.firstWhere(
    (view) => view.flutterView == tester.view,
  );
  final pixelRatio = tester.view.devicePixelRatio;
  final logical = MatrixUtils.transformRect(box.getTransformTo(null), area);
  final physical = Rect.fromLTRB(
    logical.left * pixelRatio,
    logical.top * pixelRatio,
    logical.right * pixelRatio,
    logical.bottom * pixelRatio,
  ).intersect(Offset.zero & tester.view.physicalSize);
  if (physical.isEmpty) {
    return 1;
  }
  // The tests have no other access to the pixels of the window.
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  final pixels = await tester.binding.runAsync(() async {
    final image = await layer.toImage(physical, pixelRatio: _zoom / pixelRatio);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });

  final counts = <int, int>{};
  for (var i = 0; i < pixels!.lengthInBytes; i += 4) {
    final color = pixels.getUint32(i);
    if (color & 0xFF != 0xFF) {
      continue; // Transparent, even in part: its colour on screen is unknown.
    }
    counts.update(color, (n) => n + 1, ifAbsent: () => 1);
  }
  final colors = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  if (colors.length < 2) {
    return 1;
  }
  return _contrast(_color(colors[0]), _color(colors[1]));
}

/// How much background is read around the text, in logical pixels.
const _margin = 2.0;

/// How many pixels a logical pixel is drawn with, so that thin letters keep
/// their own colour.
const _zoom = 8.0;

ui.Color _color(int rgba) => ui.Color.fromARGB(
  rgba & 0xFF,
  rgba >> 24 & 0xFF,
  rgba >> 16 & 0xFF,
  rgba >> 8 & 0xFF,
);

double _contrast(ui.Color a, ui.Color b) {
  final (first, second) = (a.computeLuminance(), b.computeLuminance());
  return (max(first, second) + 0.05) / (min(first, second) + 0.05);
}
