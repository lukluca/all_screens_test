import 'dart:math';

import 'package:all_screens_test/src/behind_modal.dart';
import 'package:all_screens_test/src/form_case.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/settle.dart';
import 'package:all_screens_test/src/text_fields.dart';
import 'package:all_screens_test/src/tolerance.dart';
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
/// A field that cannot be typed into, read-only or disabled, raises no
/// keyboard, so it may be anywhere.
///
/// The whole field must be above the keyboard. When it is taller than the room
/// left, which is what the keyboard leaves of the area it scrolls in, only the
/// line being typed into, where the cursor is, must be visible.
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
/// Of a field taller than the part of [visible] in the area it scrolls in, only
/// the line with the cursor is expected to be visible.
///
/// A field behind a modal, such as a dialog or an open drawer, is skipped, and
/// so is one that is hidden but keeps its room. One with an opacity of 0 that
/// takes taps is in use, such as one over the boxes of a one-time code: it is
/// checked. What opens while a field is typed into, such as a date picker, is
/// closed instead, so that the next fields are checked too. A read-only or
/// disabled field raises no keyboard, so it may be outside [visible].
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
      // A tap on a field behind a modal would close the modal.
      if (!isBehindModal(element) &&
          !isHiddenField(element) &&
          typedInto.add(element)) {
        final what = 'field ${typedInto.length - 1}';
        await _expectFieldAbove(
          tester,
          find.byElementPredicate((e) => e == element),
          visible,
          typedText: typedText,
          what: what,
        );
        await restore();
        // It may open late.
        await _closeOpenedOver(tester, element, what);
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
  final element = tester.element(field);
  final widget = element.widget;
  final raisesKeyboard = !tester
      .widget<EditableText>(_editableIn(field))
      .readOnly;
  await tester.ensureVisible(field);
  await settle(tester);
  if (_isTallerThanRoom(tester, field, visible)) {
    // Its centre may be under the keyboard.
    final shown = tester
        .getRect(field)
        .intersect(_shownAround(tester, field, visible));
    if (!shown.isEmpty) {
      await tester.tapAt(shown.center);
    }
  } else {
    await tester.tap(field);
  }
  await settle(tester);
  await _closeOpenedOver(tester, element, what);
  await tester.enterText(field, typedText);
  await settle(tester);
  await _closeOpenedOver(tester, element, what);

  expect(tester.takeException(), isNull);
  if (!raisesKeyboard) {
    return;
  }
  if (_isTallerThanRoom(tester, field, visible)) {
    _expectInside(
      _cursorRect(tester, field),
      _shownAround(tester, field, visible),
      'the line being typed into in $what',
      widget,
    );
  } else {
    _expectInside(tester.getRect(field), visible, what, widget);
  }
}

/// Closes the routes and the drawers that opened over [field], called [what],
/// which was not behind a modal before it was typed into.
Future<void> _closeOpenedOver(
  WidgetTester tester,
  Element field,
  String what,
) async {
  // A lazy list may have dropped the field.
  while (field.mounted && isBehindModal(field)) {
    final navigator = _navigatorToPop(field);
    if (navigator == null) {
      fail(
        'typing into $what opened a modal that cannot be closed, so the fields '
        'behind it would not be checked: ${field.widget}',
      );
    }
    // Not maybePop, which a PopScope can refuse.
    navigator.pop();
    await settle(tester);
  }
}

/// The navigator around [field] with something to close over it: a route, or
/// else what closes with the back button inside a route, as a drawer does.
///
/// Routes come first, in any navigator: [field] may itself be in a drawer,
/// which has to stay open when a dialog of an outer navigator is over it.
NavigatorState? _navigatorToPop(Element field) {
  NavigatorState? withDrawer;
  var route = ModalRoute.of(field);
  while (route != null) {
    final navigator = route.navigator;
    if (!route.isCurrent) {
      return navigator;
    }
    if (route.willHandlePopInternally) {
      withDrawer ??= navigator;
    }
    route = navigator == null ? null : ModalRoute.of(navigator.context);
  }
  return withDrawer;
}

/// Whether [field] cannot be whole in [visible], or in an area it scrolls in,
/// wherever it is scrolled to.
bool _isTallerThanRoom(WidgetTester tester, Finder field, Rect visible) {
  final areas = _scrollAreasAround(tester.element(field));
  if (areas.isNotEmpty) {
    // The outermost area stays where it is, so the keyboard may cover a part of
    // it. An area inside it can be scrolled into view: its whole height counts.
    areas.last = areas.last.intersect(visible);
  }
  final room = areas.map((area) => area.height).fold(visible.height, min);
  return tester.getSize(field).height > room;
}

/// The part of [visible] that is inside every area [field] scrolls in.
Rect _shownAround(WidgetTester tester, Finder field, Rect visible) =>
    _scrollAreasAround(
      tester.element(field),
    ).fold(visible, (shown, area) => shown.intersect(area));

/// Where the areas that [element] scrolls in are in the window, the innermost
/// first.
List<Rect> _scrollAreasAround(Element element) {
  final areas = <Rect>[];
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is Scrollable) {
      final box = ancestor.renderObject! as RenderBox;
      areas.add(
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
      );
    }
    return true;
  });
  return areas;
}

/// What Flutter builds [field] with. A disabled field has a read-only one.
Finder _editableIn(Finder field) => find.descendant(
  of: field,
  matching: find.byType(EditableText),
  matchRoot: true,
);

/// Where the cursor of [field] is in the window: as high as its line.
Rect _cursorRect(WidgetTester tester, Finder field) {
  final editable = tester
      .state<EditableTextState>(_editableIn(field))
      .renderEditable;
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    editable.getLocalRectForCaret(editable.selection!.extent),
  );
}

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
      rect.top >= visible.top - tolerance &&
          rect.bottom <= visible.bottom + tolerance,
      isTrue,
      reason:
          '$what is at $rect, not inside the area above the keyboard '
          '$visible: $widget',
    );
