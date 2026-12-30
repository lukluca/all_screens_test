import 'package:all_screens_test/src/keyboard_navigation.dart';
import 'package:all_screens_test/src/pixels.dart';
import 'package:all_screens_test/src/settle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Presses Tab [stopCount] times, and expects the focused control to be drawn
/// differently with and without focus each time (WCAG 2.4.7 Focus Visible).
///
/// It compares the pixels of the control and of [margin] logical pixels around
/// it, where a ring or the border of a text field is. Any change is accepted,
/// even one that is hard to see; the cursor of a text field is one.
///
/// Each control loses focus and takes it again, so what the app does on that,
/// such as showing an error under a field, counts as a change too.
Future<void> expectFocusVisible(
  WidgetTester tester, {
  required int stopCount,
  double margin = 24,
}) async {
  for (var i = 0; i < stopCount; i++) {
    await pressTab(tester);
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || focus is FocusScopeNode) {
      fail('Tab $i reached no control: $focus');
    }
    await _scrollIntoView(focus.context!);
    await settle(tester);

    final area = focus.rect.inflate(margin);
    Future<ByteData?> draw() =>
        drawnPixels(tester, area, zoom: tester.view.devicePixelRatio);

    final focused = await draw();
    // A cursor blinks: half a period later it is drawn if it was not before.
    await tester.pump(_cursorHalfPeriod);
    final focusedLater = await draw();

    focus.unfocus();
    await settle(tester);
    if (focus.hasPrimaryFocus) {
      fail('Tab $i: $focus does not let focus go, so it cannot be compared');
    }
    final unfocused = await draw();
    focus.requestFocus();
    await settle(tester);

    expect(
      _isSame(focused, unfocused) && _isSame(focusedLater, unfocused),
      isFalse,
      reason: 'Tab $i: $focus is drawn the same with and without focus',
    );
  }
}

const _cursorHalfPeriod = Duration(milliseconds: 500);

/// A lazy list can give focus to an item outside its viewport. A control
/// already in view stays where it is.
Future<void> _scrollIntoView(BuildContext context) async {
  for (final policy in [
    ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    ScrollPositionAlignmentPolicy.keepVisibleAtStart,
  ]) {
    if (context.mounted) {
      await Scrollable.ensureVisible(context, alignmentPolicy: policy);
    }
  }
}

bool _isSame(ByteData? a, ByteData? b) =>
    listEquals(a?.buffer.asUint8List(), b?.buffer.asUint8List());
