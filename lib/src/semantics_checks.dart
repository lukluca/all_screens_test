import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every control that can be tapped
/// meets [guideline] (WCAG 2.5.8 Target Size).
///
/// The default asks for 48x48. As Flutter's guidelines do, it skips links and
/// controls that touch the edge of the window.
void testTapTargets(
  List<ScreenCase> screens, {
  AccessibilityGuideline guideline = androidTapTargetGuideline,
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'has controls large enough to tap',
  viewports: viewports,
  check: (tester, _) => expectLater(tester, meetsGuideline(guideline)),
);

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
/// name for a screen reader. A field's hint counts as its name.
Future<void> expectScreenReaderNames(WidgetTester tester) async {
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
