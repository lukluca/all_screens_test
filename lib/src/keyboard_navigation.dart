import 'dart:math';

import 'package:all_screens_test/src/focus_visible.dart';
import 'package:all_screens_test/src/focused_control.dart';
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
///
/// Fails when one of [stops] matches more than one widget.
int? focusedStop(WidgetTester tester, List<Finder> stops) {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null || !focus.hasPrimaryFocus) {
    return null;
  }
  final rect = focusedControl(tester, focus).rect;
  final focusArea = rect.width * rect.height;
  int? best;
  var bestGap = double.infinity;
  for (var i = 0; i < stops.length; i++) {
    final matches = stops[i].evaluate().length;
    if (matches > 1) {
      fail(
        '${_nameOf(stops, i)} matches $matches widgets, and must match one. '
        'Some widgets build a part of themselves twice and draw it once, such '
        "as the label and the button of Material's DropdownMenu: find the "
        'button inside its TextField, with find.descendant',
      );
    }
    if (matches == 0 || !rect.contains(tester.getCenter(stops[i]))) {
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
  final missing = <Set<int>>[];
  for (var i = 0; i < stops.length + 1; i++) {
    missing.add(_missingStops(stops));
    if (await _tabToStop(tester, stops) == stop) {
      return;
    }
  }
  _failUnreached('Tab', stops, [stop], missing);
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

  final all = [for (var i = 0; i < stops.length; i++) i];
  _expectAllReached('Tab', stops, visited, missing);
  final start = visited.indexOf(0);
  final lap = visited.skip(start).take(stops.length).toList();
  final wrong = [
    for (var i = 1; i < lap.length; i++)
      if (lap[i] != i) i,
  ].firstOrNull;
  expect(
    lap,
    all.take(lap.length).toList(),
    reason: wrong == null
        ? null
        : _wrongStep('Tab', stops, lap[wrong - 1], lap[wrong], wrong),
  );
  final end = min(start + stops.length * 2, visited.length);
  for (var i = start + stops.length; i < end; i++) {
    final from = visited[i - 1];
    final next = _nextStop(from, 1, stops.length, visited[i], missing[i]);
    expect(
      visited[i],
      next,
      reason:
          'Tab $i did not step to the next stop: '
          '${_wrongStep('Tab', stops, from, visited[i], next)}',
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
  final missingAtStart = _missingStops(stops);
  if (missingAtStart.isNotEmpty) {
    await focusStop(tester, stops, stops.length - 1);
    controls.add(stops.length - 1);
    visited.add(stops.length - 1);
    missing.add(missingAtStart);
  }
  while (visited.length < stops.length + 1) {
    final i = visited.length;
    missing.add(_missingStops(stops));
    final stop = await _tabToStop(tester, stops, shift: true);
    expect(stop, isNotNull, reason: 'Shift+Tab $i left the screen: $_focus');
    controls.add(stop!);
    visited.add(stop);
  }

  _expectAllReached('Shift+Tab', stops, visited, missing);
  for (var i = 1; i < visited.length; i++) {
    // Only the step back to the end may skip stops that are not built.
    final skippable = i == stops.length ? missing[i] : const <int>{};
    final from = visited[i - 1];
    final next = _nextStop(from, -1, stops.length, visited[i], skippable);
    expect(
      visited[i],
      next,
      reason:
          'Shift+Tab did not step to the previous stop: '
          '${_wrongStep('Shift+Tab', stops, from, visited[i], next)}',
    );
  }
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
  await Scrollable.ensureVisible(focusedControl(tester, _focus!).element);
  await tester.pump();
  return focusedStop(tester, stops);
}

/// The stops with no widget on the screen, such as the items of a lazy list
/// far from its viewport.
Set<int> _missingStops(List<Finder> stops) => {
  for (var i = 0; i < stops.length; i++)
    if (stops[i].evaluate().isEmpty) i,
};

/// The index and the finder of [stop], for the message of a failure.
String _nameOf(List<Finder> stops, int stop) =>
    'stop $stop (${stops[stop].describeMatch(Plurality.one)})';

String _wrongStep(
  String key,
  List<Finder> stops,
  int from,
  int reached,
  int expected,
) =>
    'from ${_nameOf(stops, from)}, $key went to ${_nameOf(stops, reached)} '
    'instead of ${_nameOf(stops, expected)}';

/// Expects every one of [stops] to be in [visited]. The stops that were
/// [missing] before each press of [key] tell why one was not reached.
void _expectAllReached(
  String key,
  List<Finder> stops,
  List<int> visited,
  List<Set<int>> missing,
) {
  final unreached = [
    for (var i = 0; i < stops.length; i++)
      if (!visited.contains(i)) i,
  ];
  if (unreached.isNotEmpty) {
    _failUnreached(key, stops, unreached, missing);
  }
}

Never _failUnreached(
  String key,
  List<Finder> stops,
  List<int> unreached,
  List<Set<int>> missing,
) {
  final notBuilt = {
    for (final stop in unreached)
      if (missing.every((stops) => stops.contains(stop)) &&
          !_isBuilt(stops[stop]))
        stop,
  };
  final names = [
    for (final stop in unreached)
      if (notBuilt.contains(stop))
        '\n- ${_nameOf(stops, stop)}, which was not found'
      else
        '\n- ${_nameOf(stops, stop)}',
  ];
  const hint =
      '\nA stop that was not found may be in a lazy list that has not built '
      'it: such a list builds only what is near the window, so Tab cannot go '
      'across a large gap.';
  fail('$key never reached:${names.join()}${notBuilt.isEmpty ? '' : hint}');
}

/// Whether [finder] matches, also outside the viewport of a list, where
/// finders do not look by default.
bool _isBuilt(Finder finder) => finder
    .findInCandidates(
      collectAllElementsFrom(
        WidgetsBinding.instance.rootElement!,
        skipOffstage: false,
      ),
    )
    .isNotEmpty;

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
/// focused control each time. Fails when Tab reaches no control.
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
    final focus = focusAfterTab(i);
    final control = focusedControl(tester, focus).element;
    expect(showsFocus(control), isTrue, reason: 'Tab $i: $focus');
  }
}

/// Presses Tab [presses] times, and expects focus to stay inside a [dialog].
/// A dialog with no control to focus passes.
///
/// Fails when no widget of the exact type [dialog] is on the screen.
Future<void> expectFocusStaysIn(
  WidgetTester tester,
  Type dialog, {
  int presses = 12,
}) async {
  expect(
    find.byType(dialog),
    findsWidgets,
    reason:
        'no $dialog is on the screen: the modal did not open, or has another '
        'type',
  );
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
