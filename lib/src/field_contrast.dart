import 'dart:math';
import 'dart:ui' as ui;

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/found_somewhere.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: while each text field has focus,
/// its label and its other texts have a contrast of at least [minimumRatio]
/// (WCAG 1.4.3 Contrast), read-only fields included.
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
/// of at least [minimumRatio]. A field that cannot take focus, or that
/// is behind a dialog, is skipped.
Future<void> expectFocusedFieldContrast(
  WidgetTester tester,
  Finder fields, {
  double minimumRatio = 4.5,
}) async {
  for (var i = 0; i < fields.evaluate().length; i++) {
    final field = fields.at(i);
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    editable.focusNode.requestFocus();
    await tester.pumpAndSettle();
    if (!editable.focusNode.hasFocus) {
      continue;
    }
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    if (field.hitTestable().evaluate().isEmpty) {
      continue;
    }
    for (final paragraph in visibleParagraphs(scope: field)) {
      final text = paragraph.text.toPlainText();
      if (text.trim().isEmpty) {
        continue;
      }
      expect(
        await renderedContrast(tester, paragraph),
        greaterThanOrEqualTo(minimumRatio),
        reason: 'the contrast of "$text" in the focused field $i',
      );
    }
  }
}

/// The contrast ratio between the two most frequent colours drawn where [box]
/// is: the background's and the text's.
Future<double> renderedContrast(WidgetTester tester, RenderBox box) async {
  final view = tester.binding.renderViews.firstWhere(
    (view) => view.flutterView == tester.view,
  );
  final pixelRatio = tester.view.devicePixelRatio;
  final logical = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  ).inflate(_margin);
  final physical = Rect.fromLTRB(
    logical.left * pixelRatio,
    logical.top * pixelRatio,
    logical.right * pixelRatio,
    logical.bottom * pixelRatio,
  );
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
    counts.update(pixels.getUint32(i), (n) => n + 1, ifAbsent: () => 1);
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
