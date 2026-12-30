import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers the keyboard tests of every screen, at each window size: Tab and
/// Shift+Tab walk the focus stops in order with no trap, each stop shows its
/// focus, and focus stays inside a modal (WCAG 2.1.1 Keyboard, 2.1.2 No
/// Keyboard Trap, 2.4.3 Focus Order, 2.4.7 Focus Visible).
///
/// [showsFocus] tells whether the control focused at a context shows it.
/// [dialog] is the widget that contains a modal case, such as `AlertDialog`.
void testKeyboardNavigation(
  List<ScreenCase> screens, {
  required bool Function(BuildContext context) showsFocus,
  required Type dialog,
  List<TestViewport> viewports = const [phonePortrait, desktopWindow],
}) {
  for (final viewport in viewports) {
    for (final screen in screens) {
      group('${viewport.name}: ${screen.name}', () {
        Future<void> open(WidgetTester tester) async {
          setViewport(tester, viewport);
          await screen.open(tester);
        }

        testWidgets('Tab reaches every control, in reading order, with no '
            'trap', (tester) async {
          await open(tester);
          await expectTabOrder(tester, screen.finders);
        });

        testWidgets('Shift+Tab walks the same stops backwards', (tester) async {
          await open(tester);
          await expectReverseTabOrder(tester, screen.finders);
        });

        testWidgets('every control Tab reaches shows its focus '
            '(WCAG 2.4.7)', (tester) async {
          await open(tester);
          await expectFocusShown(
            tester,
            stopCount: screen.focusStops.length,
            showsFocus: showsFocus,
          );
        });

        if (screen.isModal) {
          testWidgets('focus never leaves the dialog for the screen behind '
              'it', (tester) async {
            await open(tester);
            await expectFocusStaysIn(tester, dialog);
          });
        }
      });
    }
  }
}

/// The finders of a case's focus stops.
extension ScreenCaseFinders on ScreenCase {
  /// Builds the finder of every focus stop, in order.
  List<Finder> get finders => [for (final stop in focusStops) stop()];
}

/// Presses Tab once, or Shift+Tab when [shift] is set.
Future<void> pressTab(WidgetTester tester, {bool shift = false}) async {
  if (shift) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) {
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.pump();
}

/// The index of the one of [stops] that has keyboard focus: the stop whose
/// centre lies inside the focused node's rectangle, or `null`.
///
/// When several do, the one closest in size to the focused node is returned.
int? focusedStop(WidgetTester tester, List<Finder> stops) {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null || !focus.hasPrimaryFocus) {
    return null;
  }
  final rect = focus.rect;
  final focusArea = rect.width * rect.height;
  int? best;
  var bestGap = double.infinity;
  for (var i = 0; i < stops.length; i++) {
    if (stops[i].evaluate().isEmpty ||
        !rect.contains(tester.getCenter(stops[i]))) {
      continue;
    }
    final stopRect = tester.getRect(stops[i]);
    final gap = (stopRect.width * stopRect.height - focusArea).abs();
    if (gap < bestGap) {
      best = i;
      bestGap = gap;
    }
  }
  return best;
}

/// Presses Tab until the stop at index [stop] has focus.
Future<void> focusStop(
  WidgetTester tester,
  List<Finder> stops,
  int stop,
) async {
  for (var i = 0; i < stops.length + 1; i++) {
    await pressTab(tester);
    if (focusedStop(tester, stops) == stop) {
      return;
    }
  }
  fail('Tab never reached stop $stop');
}

/// Expects Tab to walk [stops] in order, and to start again after the last.
///
/// The walk is read from the first stop on, wherever focus is at the start.
/// With two stops, a swapped order is the same circle and is not reported.
Future<void> expectTabOrder(WidgetTester tester, List<Finder> stops) async {
  final visited = <int>[];
  for (var i = 0; i < stops.length * 2 + 2; i++) {
    await pressTab(tester);
    final stop = focusedStop(tester, stops);
    expect(stop, isNotNull, reason: 'Tab $i landed on an unknown control');
    visited.add(stop!);
  }

  final all = [for (var i = 0; i < stops.length; i++) i];
  expect(visited.toSet(), all.toSet());
  final lap = visited.skip(visited.indexOf(0)).take(stops.length * 2).toList();
  expect(lap, [...all, ...all].take(lap.length).toList());
}

/// Expects Shift+Tab to walk [stops] backwards, and to start again from the
/// last after the first.
Future<void> expectReverseTabOrder(
  WidgetTester tester,
  List<Finder> stops,
) async {
  final visited = <int>[];
  for (var i = 0; i < stops.length + 1; i++) {
    await pressTab(tester, shift: true);
    final stop = focusedStop(tester, stops);
    expect(stop, isNotNull, reason: 'Shift+Tab $i left the screen');
    visited.add(stop!);
  }

  expect(visited.toSet(), {for (var i = 0; i < stops.length; i++) i});
  for (var i = 1; i < visited.length; i++) {
    expect(
      visited[i],
      (visited[i - 1] - 1 + stops.length) % stops.length,
      reason: 'Shift+Tab did not step to the previous stop',
    );
  }
}

/// Presses Tab [stopCount] times, and expects [showsFocus] to accept the
/// focused control each time.
Future<void> expectFocusShown(
  WidgetTester tester, {
  required int stopCount,
  required bool Function(BuildContext context) showsFocus,
}) async {
  for (var i = 0; i < stopCount; i++) {
    await pressTab(tester);
    final focus = FocusManager.instance.primaryFocus!;
    expect(showsFocus(focus.context!), isTrue, reason: 'Tab $i: $focus');
  }
}

/// Presses Tab [presses] times, and expects focus to stay inside a [dialog].
Future<void> expectFocusStaysIn(
  WidgetTester tester,
  Type dialog, {
  int presses = 12,
}) async {
  for (var i = 0; i < presses; i++) {
    await pressTab(tester);
    final focused = find.byElementPredicate(
      (element) => element == FocusManager.instance.primaryFocus!.context,
    );
    expect(
      find.ancestor(of: focused, matching: find.byType(dialog)),
      findsWidgets,
      reason: 'Tab $i reached a control outside the dialog',
    );
  }
}
