import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// One screen, or one dialog, of the app under test.
class ScreenCase {
  /// Creates a case named [name], shown by [open].
  const ScreenCase(
    this.name,
    this.open, {
    required this.focusStops,
    this.isModal = false,
  });

  /// For test descriptions; unique in a list of cases.
  final String name;

  /// Pumps this screen onto the tester's surface, settled and ready to use.
  ///
  /// It must follow the tester's window size, view insets and
  /// `platformDispatcher.textScaleFactor`, which the checks set before it runs.
  ///
  /// It must be repeatable: `testTextGrowth` and `testTruncatedText` call it
  /// two or more times in one test and compare the results, and
  /// `testFocusedFieldContrast` and `testMaxWidth` open several screens in one
  /// test. The widget tree is emptied in between, but state kept outside it,
  /// such as a global store, a router or a controller created once, carries
  /// over. Create or reset that state here.
  final Future<void> Function(WidgetTester tester) open;

  /// The controls a keyboard user reaches with Tab, in the order they must be
  /// reached. A finder per stop: the control that has focus is the one whose
  /// rectangle contains the finder's centre. Disabled controls are not stops.
  ///
  /// Empty for a screen with no controls, where Tab must reach nothing.
  final List<Finder Function()> focusStops;

  /// Whether this case is a dialog on top of another screen, whose keyboard
  /// focus must stay inside it.
  final bool isModal;
}

/// Opens [screen] from scratch with the system text scale at [scale].
Future<void> openAtScale(
  WidgetTester tester,
  ScreenCase screen,
  double scale,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  setTextScale(tester, scale);
  await screen.open(tester);
}

/// Looks up a case by its name.
extension ScreenCaseByName on Iterable<ScreenCase> {
  /// The only case called [name]; throws an [ArgumentError] when there is none
  /// or more than one.
  ScreenCase named(String name) {
    final matches = where((screen) => screen.name == name).toList();
    if (matches.length != 1) {
      throw ArgumentError.value(name, 'name', '${matches.length} screens');
    }
    return matches.single;
  }
}
