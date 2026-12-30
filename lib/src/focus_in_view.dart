import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/keyboard_navigation.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/settle.dart';
import 'package:all_screens_test/src/soft_keyboard.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: the control Tab gives focus to is
/// never entirely hidden, by a fixed bar, by the on-screen keyboard or by the
/// edge of the window (WCAG 2.4.11 Focus Not Obscured).
///
/// While a text field that can be edited has focus, a keyboard
/// [keyboardHeight] logical pixels high is up; 0 is no keyboard.
void testFocusInView(
  List<ScreenCase> screens, {
  double keyboardHeight = 200,
  List<TestViewport> viewports = softKeyboardViewports,
}) => testEachScreen(
  screens,
  'keeps the focused control in view',
  viewports: viewports,
  check: (tester, screen) => expectFocusInView(
    tester,
    stopCount: screen.focusStops.length,
    keyboardHeight: keyboardHeight,
  ),
);

/// Presses Tab [stopCount] times, and expects a part of the focused control to
/// be in the window with nothing over it each time.
///
/// While a text field that can be edited has focus, a keyboard
/// [keyboardHeight] logical pixels high is up.
Future<void> expectFocusInView(
  WidgetTester tester, {
  required int stopCount,
  double keyboardHeight = 0,
}) async {
  for (var i = 0; i < stopCount; i++) {
    await pressTab(tester);
    final focus = FocusManager.instance.primaryFocus!;
    final field = focus.context!.findAncestorWidgetOfExactType<EditableText>();
    final opensKeyboard = field != null && !field.readOnly;
    final visible = raiseSoftKeyboard(
      tester,
      opensKeyboard ? keyboardHeight : 0,
    );
    await settle(tester);
    expect(
      _isInView(tester, focus, visible),
      isTrue,
      reason: 'Tab $i: $focus at ${focus.rect} is hidden',
    );
  }
}

/// Whether one of a grid of points of the control with [focus], inside
/// [visible], is hit by a tap.
bool _isInView(WidgetTester tester, FocusNode focus, Rect visible) {
  final shown = focus.rect.intersect(visible);
  if (shown.width <= 0 || shown.height <= 0) {
    return false;
  }
  final control = focus.context!.findRenderObject()!;
  for (var x = 1; x < _gridSize; x++) {
    for (var y = 1; y < _gridSize; y++) {
      final point =
          shown.topLeft +
          Offset(shown.width * x / _gridSize, shown.height * y / _gridSize);
      final hit = tester.hitTestOnBinding(point);
      if (hit.path.any((entry) => entry.target == control)) {
        return true;
      }
    }
  }
  return false;
}

const _gridSize = 10;
