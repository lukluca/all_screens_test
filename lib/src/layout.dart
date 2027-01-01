import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/found_somewhere.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/shown.dart';
import 'package:all_screens_test/src/text_fields.dart';
import 'package:all_screens_test/src/tolerance.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: nothing overflows, and every focus
/// stop receives a tap (WCAG 1.3.4 Orientation, 1.4.10 Reflow).
///
/// [textFields] are the types of the app's text fields, such as `{TextField}`.
void testLayout(
  List<ScreenCase> screens, {
  required Set<Type> textFields,
  List<TestViewport> viewports = allViewports,
}) => testEachScreen(
  screens,
  'lays out without overflow and every control is reachable',
  viewports: viewports,
  check: (tester, screen) =>
      expectLaidOut(tester, screen, textFields: textFields),
);

/// Registers a test per screen and window: no widget found by [finder] is
/// wider than [maxWidth]. One more test fails when [finder] matches on no
/// screen.
void testMaxWidth(
  List<ScreenCase> screens, {
  required String description,
  required Finder Function() finder,
  required double maxWidth,
  required List<TestViewport> viewports,
}) {
  testEachScreen(
    screens,
    'has no $description wider than ${maxWidth.toInt()}',
    viewports: viewports,
    check: (tester, _) => expectMaxWidth(tester, finder(), maxWidth),
  );
  testFoundSomewhere(
    screens,
    description: description,
    finder: finder,
    viewports: viewports,
  );
}

/// Expects the open [screen] to have thrown no layout error, and to throw none
/// when the page is scrolled through. Then expects each of its focus stops to
/// receive a tap.
Future<void> expectLaidOut(
  WidgetTester tester,
  ScreenCase screen, {
  required Set<Type> textFields,
}) async {
  await scrollThrough(
    tester,
    () async => expect(tester.takeException(), isNull),
  );
  for (final stop in screen.focusStops) {
    await expectReceivesTap(tester, stop(), textFields: textFields);
  }
  expect(tester.takeException(), isNull);
}

/// Expects [control] to be on the page once, and to receive a tap at its
/// centre after being scrolled into view.
///
/// When it is not built yet, as below the fold of a `ListView`, the page is
/// scrolled through to find it. Two matches in a lazy list are reported only
/// when they are built together.
///
/// A [control] inside one of [textFields], such as its floating label, stands
/// for the whole field. So does a widget around the field that takes its taps
/// and has its size, such as a `GestureDetector` with the field in an
/// [AbsorbPointer].
Future<void> expectReceivesTap(
  WidgetTester tester,
  Finder control, {
  required Set<Type> textFields,
}) async {
  await scrollUntilFound(tester, control);
  expect(control, findsOneWidget, reason: 'a control is missing or doubled');
  final field = find.ancestor(
    of: control,
    matching: findTextFields(textFields),
  );
  final isField = field.evaluate().isNotEmpty;
  final target = isField ? field : control;
  final receivesTap = await scrollUntilShown(
    tester,
    tester.element(target),
    () =>
        target.hitTestable().evaluate().isNotEmpty ||
        isField && isTappedAround(tester, tester.renderObject(target)),
  );
  expect(
    receivesTap,
    isTrue,
    reason:
        'a control does not receive a tap, even after scrolling: '
        '${control.describeMatch(Plurality.one)}',
  );
}

/// Expects no widget found by [finder] to be wider than [maxWidth], scrolling
/// through the page to reach them all.
Future<void> expectMaxWidth(
  WidgetTester tester,
  Finder finder,
  double maxWidth,
) => scrollThrough(tester, () async {
  for (final element in finder.evaluate()) {
    final width = (element.renderObject! as RenderBox).size.width;
    expect(
      width,
      lessThanOrEqualTo(maxWidth + tolerance),
      reason: '${element.widget} is $width wide',
    );
  }
});
