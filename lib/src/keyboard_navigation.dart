import 'dart:math';

import 'package:all_screens_test/src/focus_visible.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers the keyboard tests of every screen, at each window size: Tab and
/// Shift+Tab walk the focus stops in order with no trap, each stop shows its
/// focus, and focus stays inside the [ScreenCase.modal] of a case (WCAG 2.1.1
/// Keyboard, 2.1.2 No Keyboard Trap, 2.4.3 Focus Order, 2.4.7 Focus Visible).
///
/// Without [showsFocus], a control shows its focus when its pixels change with
/// it: see [expectFocusVisible]. An app that wants more than any change, such
/// as its own focus ring, gives [showsFocus].
///
/// [showsFocus] tells whether the control focused at a context shows it. It
/// must read what is drawn on focus, such as the colour of a border. Checking
/// only that a focus ring widget exists is not enough: the widget is usually in
/// the tree without focus too, so the test passes even if it draws nothing.
void testKeyboardNavigation(
  List<ScreenCase> screens, {
  bool Function(BuildContext context)? showsFocus,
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
          final stopCount = screen.focusStops.length;
          await (showsFocus == null
              ? expectFocusVisible(tester, stopCount: stopCount)
              : expectFocusShown(
                  tester,
                  stopCount: stopCount,
                  showsFocus: showsFocus,
                ));
        });

        if (screen.modal case final modal?) {
          testWidgets('focus never leaves the modal for the screen behind '
              'it', (tester) async {
            await open(tester);
            await expectFocusStaysIn(tester, modal);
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
  final visited = <int?>[];
  final missing = <Set<int>>[];
  for (var i = 0; i < stops.length + 1; i++) {
    missing.add(_missingStops(stops));
    visited.add(await _tabToStop(tester, stops));
    if (visited.last == stop) {
      return;
    }
  }
  fail(_notReached('Tab', stops, [stop], visited, missing, 1));
}

/// Expects Tab to walk [stops] in order, and to start again after the last.
/// With no [stops], expects Tab to reach no control.
///
/// The walk is read from the first stop on, wherever focus is at the start.
/// With two stops, a swapped order is the same circle and is not reported.
///
/// A lazy list, such as a `ListView`, must be at its start. Once its first
/// items are no longer built, Tab may start again from the first one that is.
Future<void> expectTabOrder(WidgetTester tester, List<Finder> stops) async {
  if (stops.isEmpty) {
    await _expectNoControl(tester);
    return;
  }
  final controls = _StopControls(stops);
  final visited = <int>[];
  final missing = <Set<int>>[];
  for (var i = 0; i < stops.length * 2 + 2; i++) {
    missing.add(_missingStops(stops));
    final stop = await _tabToStop(tester, stops);
    expect(
      stop,
      isNotNull,
      reason: 'Tab $i landed on an unknown control: $_focus',
    );
    controls.add(stop!);
    visited.add(stop);
  }

  _expectAllReached('Tab', stops, visited, missing, 1);
  final start = visited.indexOf(0);
  final lap = visited.skip(start).take(stops.length).toList();
  for (var i = 1; i < lap.length; i++) {
    _expectStep('Tab', stops, from: lap[i - 1], to: lap[i], next: i);
  }
  final end = min(start + stops.length * 2, visited.length);
  for (var i = start + stops.length; i < end; i++) {
    final (from, to) = (visited[i - 1], visited[i]);
    _expectStep(
      'Tab',
      stops,
      from: from,
      to: to,
      next: _nextStop(from, 1, stops.length, to, missing[i]),
    );
  }
}

/// Expects Shift+Tab to walk [stops] backwards, and to start again from the
/// last after the first. With no [stops], expects it to reach no control.
///
/// When some of [stops] are not built yet, as in a lazy list, Tab first walks
/// to the last one.
Future<void> expectReverseTabOrder(
  WidgetTester tester,
  List<Finder> stops,
) async {
  if (stops.isEmpty) {
    await _expectNoControl(tester, shift: true);
    return;
  }
  final controls = _StopControls(stops);
  final visited = <int>[];
  final missing = <Set<int>>[];
  if (_missingStops(stops).isNotEmpty) {
    await focusStop(tester, stops, stops.length - 1);
    controls.add(stops.length - 1);
    visited.add(stops.length - 1);
    missing.add(const {});
  }
  while (visited.length < stops.length + 1) {
    final i = visited.length;
    missing.add(_missingStops(stops));
    final stop = await _tabToStop(tester, stops, shift: true);
    expect(stop, isNotNull, reason: 'Shift+Tab $i left the screen: $_focus');
    controls.add(stop!);
    visited.add(stop);
  }

  _expectAllReached('Shift+Tab', stops, visited, missing, -1);
  for (var i = 1; i < visited.length; i++) {
    // Only the step back to the end may skip stops that are not built.
    final skippable = i == stops.length ? missing[i] : const <int>{};
    final (from, to) = (visited[i - 1], visited[i]);
    _expectStep(
      'Shift+Tab',
      stops,
      from: from,
      to: to,
      next: _nextStop(from, -1, stops.length, to, skippable),
    );
  }
}

/// Names the stop at [index] for a failure, such as `stop 1 (widget with text
/// "Email")`.
String _nameOf(List<Finder> stops, int index) =>
    'stop $index (${stops[index].describeMatch(Plurality.one)})';

/// Expects [key] to have gone from the stop [from] to [next], and not to
/// another one.
void _expectStep(
  String key,
  List<Finder> stops, {
  required int from,
  required int to,
  required int next,
}) => expect(
  to,
  next,
  reason:
      '$key went from ${_nameOf(stops, from)} to ${_nameOf(stops, to)}, '
      'instead of ${_nameOf(stops, next)}',
);

/// Expects each of [stops] to be one of the [visited] ones.
void _expectAllReached(
  String key,
  List<Finder> stops,
  List<int> visited,
  List<Set<int>> missing,
  int step,
) {
  final skipped = [
    for (var i = 0; i < stops.length; i++)
      if (!visited.contains(i)) i,
  ];
  if (skipped.isNotEmpty) {
    fail(_notReached(key, stops, skipped, visited, missing, step));
  }
}

/// Says that [key] never reached the [skipped] stops, and which ones were not
/// built when it passed over them. [missing] are the stops that were not built
/// before each press, and [visited] the ones it reached.
String _notReached(
  String key,
  List<Finder> stops,
  List<int> skipped,
  List<int?> visited,
  List<Set<int>> missing,
  int step,
) {
  final unbuilt = [
    for (final stop in skipped)
      if (_wasUnbuilt(stop, stops.length, visited, missing, step)) stop,
  ];
  String names(List<int> indexes) =>
      indexes.map((i) => _nameOf(stops, i)).join(', ');
  final message = '$key never reached ${names(skipped)}.';
  if (unbuilt.isEmpty) {
    return message;
  }
  return '$message\n'
      'Not built when $key passed over it: ${names(unbuilt)}. A lazy list, '
      'such as a ListView, builds only what is near the window, so $key cannot '
      'go across a large gap between two controls. If there is no such list, '
      'the finder may match nothing.';
}

/// Whether [stop] was not built when Tab left the last stop it reached before
/// it, going by [step].
bool _wasUnbuilt(
  int stop,
  int count,
  List<int?> visited,
  List<Set<int>> missing,
  int step,
) {
  for (var i = 1; i < count; i++) {
    final before = (stop - step * i) % count;
    if (visited.contains(before)) {
      return [
        for (var press = 1; press < visited.length; press++)
          if (visited[press - 1] == before) missing[press],
      ].any((unbuilt) => unbuilt.contains(stop));
    }
  }
  return missing.last.contains(stop);
}

FocusNode? get _focus => FocusManager.instance.primaryFocus;

/// Whether focus is on a control, and not on a whole route or on a node that
/// Tab skips.
bool get _isOnControl {
  final focus = _focus;
  return focus != null && focus is! FocusScopeNode && !focus.skipTraversal;
}

Future<void> _expectNoControl(WidgetTester tester, {bool shift = false}) async {
  await pressTab(tester, shift: shift);
  expect(
    _isOnControl,
    isFalse,
    reason:
        '${shift ? 'Shift+Tab' : 'Tab'} reached a control on a screen with '
        'no focus stops: $_focus',
  );
}

/// Presses Tab and returns the stop that has focus.
///
/// A lazy list can give focus to an item outside its viewport, which finders
/// skip: the item is then scrolled into view.
Future<int?> _tabToStop(
  WidgetTester tester,
  List<Finder> stops, {
  bool shift = false,
}) async {
  await pressTab(tester, shift: shift);
  final stop = focusedStop(tester, stops);
  if (stop != null || !_isOnControl) {
    return stop;
  }
  await Scrollable.ensureVisible(_focus!.context!);
  await tester.pump();
  return focusedStop(tester, stops);
}

/// The stops with no widget on the screen, such as the items of a lazy list
/// far from its viewport.
Set<int> _missingStops(List<Finder> stops) => {
  for (var i = 0; i < stops.length; i++)
    if (stops[i].evaluate().isEmpty) i,
};

/// The stop that must follow [from] in the direction of [step], out of
/// [count]. The [missing] ones on the way to [reached] are skipped.
int _nextStop(int from, int step, int count, int reached, Set<int> missing) {
  var next = (from + step) % count;
  while (next != reached && next != from && missing.contains(next)) {
    next = (next + step) % count;
  }
  return next;
}

/// The control that took focus on each stop.
class _StopControls {
  _StopControls(this._stops);

  final List<Finder> _stops;
  final _nodes = <int, FocusNode>{};

  /// Records the focused control as the one of [stop], and fails when another
  /// control on the screen already is: one of the two is not declared.
  void add(int stop) {
    final focus = _focus!;
    final known = _nodes[stop];
    // A lazy list disposes an item and builds it again with a new node.
    if (known != null && known != focus && (known.context?.mounted ?? false)) {
      fail(
        'Two controls take focus on ${_nameOf(_stops, stop)}, so one is an '
        'undeclared control: $known and $focus',
      );
    }
    _nodes[stop] = focus;
  }
}

/// Presses Tab [stopCount] times, and expects [showsFocus] to accept the
/// focused control each time.
///
/// [showsFocus] must read what is drawn on focus, and not only check that a
/// focus ring widget exists: see [testKeyboardNavigation].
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
/// A dialog with no control to focus passes.
Future<void> expectFocusStaysIn(
  WidgetTester tester,
  Type dialog, {
  int presses = 12,
}) async {
  for (var i = 0; i < presses; i++) {
    await pressTab(tester);
    if (!_isOnControl) {
      continue;
    }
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
