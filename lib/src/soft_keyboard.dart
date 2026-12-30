import 'dart:math';

import 'package:all_screens_test/src/form_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/settle.dart';
import 'package:all_screens_test/src/text_fields.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers two tests per form and window, with an on-screen keyboard
/// [keyboardHeight] logical pixels high: the field being typed into and the
/// submit control stay above it.
///
/// The keyboard is a bottom view inset: only the space it takes is simulated.
/// [textFields] are the types of the app's text fields, such as `{TextField}`,
/// and [typedText] what is typed into each one. A field of another type fails,
/// unless it is read-only.
///
/// The whole field must be above the keyboard, its helper text included. When
/// it is taller than the room left there, as on a small phone on its side, only
/// the line being typed into, where the cursor is, must be visible. The room is
/// what the keyboard leaves of the scrolling area the field is in, so a fixed
/// app bar takes some of it.
void testSoftKeyboard(
  List<FormCase> forms, {
  required Set<Type> textFields,
  String typedText = 'typed text',
  double keyboardHeight = 200,
  List<TestViewport> viewports = softKeyboardViewports,
}) {
  for (final form in forms) {
    for (final viewport in viewports) {
      group('${form.screen.name}, keyboard up, ${viewport.name}', () {
        Future<Rect> open(WidgetTester tester) async {
          setViewport(tester, viewport);
          final visible = raiseSoftKeyboard(tester, keyboardHeight);
          await form.screen.open(tester);
          return visible;
        }

        testWidgets('the field being typed into stays above the keyboard', (
          tester,
        ) async {
          final visible = await open(tester);
          await expectNoOtherTextFields(tester, textFields, readOnly: false);
          await expectFieldsAbove(
            tester,
            findTextFields(textFields),
            visible,
            typedText: typedText,
          );
        });

        testWidgets('the submit button can be scrolled above the keyboard', (
          tester,
        ) async {
          final visible = await open(tester);
          await expectScrollsInto(tester, form.submit(), visible);
        });
      });
    }
  }
}

/// Covers the bottom [height] logical pixels of the window with a keyboard for
/// the current test, and returns the area above it.
Rect raiseSoftKeyboard(WidgetTester tester, double height) {
  final pixelRatio = tester.view.devicePixelRatio;
  tester.view.viewInsets = FakeViewPadding(bottom: height * pixelRatio);
  addTearDown(tester.view.resetViewInsets);
  final window = tester.view.physicalSize / pixelRatio;
  return Offset.zero & Size(window.width, window.height - height);
}

/// Types [typedText] into each of [fields], scrolling through the page to reach
/// them all, and expects the field to stay inside [visible] while it is typed
/// into.
///
/// Of a field taller than the room left, only the line with the cursor must be
/// visible: see [testSoftKeyboard].
Future<void> expectFieldsAbove(
  WidgetTester tester,
  Finder fields,
  Rect visible, {
  required String typedText,
}) async {
  final typedInto = <Element>{};
  await scrollThrough(tester, () async {
    final restore = _scrollPositions(tester);
    // Typing scrolls the page, and a lazy list then drops some fields and
    // builds others: each one is looked up from the same scroll position.
    for (var i = 0; i < fields.evaluate().length; i++) {
      final element = fields.evaluate().elementAt(i);
      if (typedInto.add(element)) {
        await _expectFieldAbove(
          tester,
          find.byElementPredicate((e) => e == element),
          visible,
          typedText: typedText,
          what: 'field ${typedInto.length - 1}',
        );
        await restore();
      }
    }
  });
  expect(typedInto, isNotEmpty, reason: 'the form has no text field');
}

Future<void> _expectFieldAbove(
  WidgetTester tester,
  Finder field,
  Rect visible, {
  required String typedText,
  required String what,
}) async {
  final widget = tester.widget(field);
  await tester.ensureVisible(field);
  await settle(tester);
  await _tapField(tester, field, visible);
  await settle(tester);
  await tester.enterText(field, typedText);
  await settle(tester);

  expect(tester.takeException(), isNull);
  final rect = tester.getRect(field);
  final room = _roomAround(tester.element(field), visible);
  if (rect.height <= room.height) {
    _expectInside(rect, visible, what, widget);
  } else {
    _expectInside(
      _cursorRect(tester, field),
      room.area,
      'the cursor of $what, which is taller than the room left,',
      widget,
    );
  }
}

/// Taps [field], or the part of it that is shown when it is taller than the
/// room left: its centre can then be under the keyboard or another control.
Future<void> _tapField(WidgetTester tester, Finder field, Rect visible) {
  final rect = tester.getRect(field);
  final room = _roomAround(tester.element(field), visible);
  final shown = rect.intersect(room.area);
  return rect.height <= room.height || shown.isEmpty
      ? tester.tap(field)
      : tester.tapAt(shown.center);
}

/// The part of [visible] that the scrolling areas around [field] leave to it,
/// and the height a field can have there and still be shown whole.
///
/// An area inside another one can be partly scrolled out of view: its whole
/// height counts, as the outer one can show it all.
({Rect area, double height}) _roomAround(Element field, Rect visible) {
  var area = visible;
  var height = visible.height;
  var scrollable = field.findAncestorStateOfType<ScrollableState>();
  while (scrollable != null) {
    final rect = _globalRect(
      scrollable.context.findRenderObject()! as RenderBox,
    );
    final outer = scrollable.context.findAncestorStateOfType<ScrollableState>();
    final shown = outer == null ? rect.intersect(visible) : rect;
    height = min(height, shown.height);
    area = area.intersect(rect);
    scrollable = outer;
  }
  return (area: area, height: height);
}

/// Where the cursor is in [field]: as high as the line being typed into.
Rect _cursorRect(WidgetTester tester, Finder field) {
  final editable = tester
      .state<EditableTextState>(
        find.descendant(
          of: field,
          matching: find.byType(EditableText),
          matchRoot: true,
        ),
      )
      .renderEditable;
  final selection = editable.selection;
  final position = selection != null && selection.isValid
      ? selection.extent
      : const TextPosition(offset: 0);
  return _globalRect(editable, editable.getLocalRectForCaret(position));
}

/// [rect] of [box], or the whole of it, in the window.
Rect _globalRect(RenderBox box, [Rect? rect]) => MatrixUtils.transformRect(
  box.getTransformTo(null),
  rect ?? Offset.zero & box.size,
);

/// Records where every scrolling area is, and returns what puts them back.
Future<void> Function() _scrollPositions(WidgetTester tester) {
  final offsets = {
    for (final area in tester.stateList<ScrollableState>(
      find.byType(Scrollable),
    ))
      if (area.position.hasPixels) area: area.position.pixels,
  };
  return () async {
    for (final MapEntry(key: area, value: offset) in offsets.entries) {
      if (area.mounted && area.position.pixels != offset) {
        area.position.jumpTo(offset);
      }
    }
    await settle(tester);
  };
}

/// Expects [control] to fit inside [visible] once it is scrolled into view.
///
/// When it is not built yet, as below the fold of a `ListView`, the page is
/// scrolled through to find it.
///
/// Only what [control] finds is measured: give the whole button, not its label.
Future<void> expectScrollsInto(
  WidgetTester tester,
  Finder control,
  Rect visible,
) async {
  await scrollUntilFound(tester, control);
  expect(control, findsOneWidget);
  final widget = tester.widget(control);
  await tester.ensureVisible(control);
  await settle(tester);

  expect(tester.takeException(), isNull);
  _expectInside(tester.getRect(control), visible, 'the submit button', widget);
}

void _expectInside(Rect rect, Rect visible, String what, Widget widget) =>
    expect(
      rect.top >= visible.top && rect.bottom <= visible.bottom,
      isTrue,
      reason:
          '$what is at $rect, not inside the area above the keyboard '
          '$visible: $widget',
    );
