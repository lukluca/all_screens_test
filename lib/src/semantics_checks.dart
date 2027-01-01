import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/tap_target_size.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every control that can be tapped
/// meets [guideline] (WCAG 2.5.8 Target Size).
///
/// The default asks for 48x48. See [expectTapTargets].
void testTapTargets(
  List<ScreenCase> screens, {
  AccessibilityGuideline guideline = androidTapTargetGuideline,
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'has controls large enough to tap',
  viewports: viewports,
  check: (tester, _) => expectTapTargets(tester, guideline: guideline),
);

/// Expects every control that can be tapped to meet [guideline], scrolling
/// through the page to reach them all.
///
/// As Flutter's guidelines do, it skips links and controls that touch the edge
/// of the window, except that it measures one as wide as the window, such as a
/// row of a list, when it is clear of the top and the bottom. A control that is
/// partly scrolled out of view is measured where it is whole.
///
/// A [guideline] of another type than Flutter's own tap target ones is
/// evaluated as it is at each scroll position.
Future<void> expectTapTargets(
  WidgetTester tester, {
  AccessibilityGuideline guideline = androidTapTargetGuideline,
}) => scrollThrough(tester, () => expectMeetsGuideline(tester, guideline));

/// Registers a test per screen and window: every control that can be tapped,
/// and every text field, has a name for a screen reader (WCAG 4.1.2 Name,
/// Role, Value).
void testScreenReaderNames(
  List<ScreenCase> screens, {
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'names every control for a screen reader',
  viewports: viewports,
  check: (tester, _) => expectScreenReaderNames(tester),
);

/// Expects every control that can be tapped, and every text field, to have a
/// name for a screen reader, scrolling through the page to reach them all. A
/// field's hint counts as its name.
Future<void> expectScreenReaderNames(WidgetTester tester) =>
    scrollThrough(tester, () => _expectNamesInWindow(tester));

Future<void> _expectNamesInWindow(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

  final unnamed = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (!node.isMergedIntoParent &&
        data.flagsCollection.isTextField &&
        !data.flagsCollection.isHidden &&
        data.label.isEmpty &&
        data.hint.isEmpty &&
        data.tooltip.isEmpty) {
      unnamed.add(node);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  for (final view in tester.binding.renderViews) {
    visit(view.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  expect(unnamed, isEmpty, reason: 'text fields with no name');
}
