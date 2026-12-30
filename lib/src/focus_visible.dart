import 'dart:math';
import 'dart:typed_data';

import 'package:all_screens_test/src/keyboard_navigation.dart';
import 'package:all_screens_test/src/pixels.dart';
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
///
/// Pixels that move without focus are left out, such as those of a progress
/// indicator near the control. A focus drawn only on them is not seen.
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
    await _settle(tester);

    final area = focus.rect.inflate(margin);
    Future<Picture?> draw() =>
        drawnPixels(tester, area, zoom: tester.view.devicePixelRatio);

    final focused = await draw();
    // A cursor blinks: half a period later it is drawn if it was not before.
    await tester.pump(_cursorHalfPeriod);
    final focusedLater = await draw();

    focus.unfocus();
    await _settle(tester);
    if (focus.hasPrimaryFocus) {
      fail('Tab $i: $focus does not let focus go, so it cannot be compared');
    }
    final unfocused = _StillPixels(await draw());
    // Frames are still scheduled only if an animation did not end.
    for (
      var i = 1;
      i < _animationPictures && tester.binding.hasScheduledFrame;
      i++
    ) {
      await tester.pump(_animationStep);
      unfocused.keepSame(await draw());
    }
    focus.requestFocus();
    await _settle(tester);

    expect(
      unfocused.differFrom(focused) || unfocused.differFrom(focusedLater),
      isTrue,
      reason: 'Tab $i: $focus is drawn the same with and without focus',
    );
  }
}

const _cursorHalfPeriod = Duration(milliseconds: 500);

/// The pictures of an animation cover about 3 seconds, longer than a turn of
/// Material's progress indicators. The step is not a divisor of their periods,
/// so that each turn is caught at different points.
const _animationPictures = 80;
const _animationStep = Duration(milliseconds: 37);

/// Waits for the animations to end, for 2 seconds at most. Not pumpAndSettle,
/// which fails on a screen with a progress indicator.
Future<void> _settle(WidgetTester tester) async {
  var frames = 0;
  do {
    await tester.pump(const Duration(milliseconds: 100));
    frames++;
  } while (tester.binding.hasScheduledFrame && frames < 20);
}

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

/// The pixels that are the same in several pictures of one area.
class _StillPixels {
  _StillPixels(Picture? picture)
    : _first = _pixels(picture),
      _width = picture?.width ?? 0;

  final Uint32List _first;
  final int _width;
  late final _moves = Uint8List(_first.length);

  static Uint32List _pixels(Picture? picture) =>
      picture?.pixels.buffer.asUint32List() ?? Uint32List(0);

  /// Leaves out the pixels that [picture] draws differently.
  void keepSame(Picture? picture) {
    final pixels = _pixels(picture);
    for (var i = 0; i < _first.length; i++) {
      if (pixels[i] != _first[i]) {
        _moves[i] = 1;
      }
    }
  }

  /// Whether [picture] draws one of these pixels differently.
  bool differFrom(Picture? picture) {
    final pixels = _pixels(picture);
    for (var i = 0; i < _first.length; i++) {
      if (pixels[i] != _first[i] && !_isByMoving(i)) {
        return true;
      }
    }
    return false;
  }

  /// Whether the pixel at [index], or one that touches it, moves.
  ///
  /// At the edge of a shape that turns, a pixel can change its shade so rarely
  /// that no picture catches it, while the ones next to it are seen to move.
  bool _isByMoving(int index) {
    final column = index % _width;
    for (var y = index - column - _width; y <= index + _width; y += _width) {
      if (y < 0 || y >= _moves.length) {
        continue;
      }
      for (var x = max(column - 1, 0); x <= column + 1 && x < _width; x++) {
        if (_moves[y + x] == 1) {
          return true;
        }
      }
    }
    return false;
  }
}
