import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/semantics_nodes.dart';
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
/// partly scrolled out of view is measured where it is whole. A
/// `SelectableText` is a text and not a control, so it is skipped. A read-only
/// `TextField` or `CupertinoTextField` is measured when it has an `onTap`.
///
/// A [guideline] of another type than Flutter's own tap target ones is
/// evaluated as it is at each scroll position.
Future<void> expectTapTargets(
  WidgetTester tester, {
  AccessibilityGuideline guideline = androidTapTargetGuideline,
}) => scrollThrough(tester, () => expectMeetsGuideline(tester, guideline));

/// Registers a test per screen and window: every control that can be tapped or
/// adjusted, such as a slider, and every text field, has a name for a screen
/// reader (WCAG 4.1.2 Name, Role, Value). See [expectScreenReaderNames].
void testScreenReaderNames(
  List<ScreenCase> screens, {
  List<TestViewport> viewports = const [phonePortrait],
}) => testEachScreen(
  screens,
  'names every control for a screen reader',
  viewports: viewports,
  check: (tester, _) => expectScreenReaderNames(tester),
);

/// Expects every control that can be tapped or adjusted, and every text field,
/// to have a name for a screen reader, scrolling through the page to reach them
/// all. A field's hint counts as its name. A `SelectableText` needs none: a
/// screen reader reads its text.
///
/// The value of a slider, such as "50%", is not a name. The label of a
/// `Semantics` around it is, as long as it holds nothing else than controls to
/// adjust, such as the two thumbs of a `RangeSlider`.
Future<void> expectScreenReaderNames(WidgetTester tester) =>
    scrollThrough(tester, () => _expectNamesInWindow(tester));

Future<void> _expectNamesInWindow(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

  final texts = selectableTextNodes();
  final fields = <SemanticsNode>[];
  final adjustable = <SemanticsNode>[];
  void visit(SemanticsNode node, {required bool inNamedGroup}) {
    final data = node.getSemanticsData();
    final named = data.label.isNotEmpty || data.tooltip.isNotEmpty;
    if (!node.isMergedIntoParent && !data.flagsCollection.isHidden && !named) {
      if (data.flagsCollection.isTextField) {
        if (data.hint.isEmpty && !texts.contains(node)) {
          fields.add(node);
        }
      } else if (_isAdjustable(data) &&
          !inNamedGroup &&
          !_isNamedByValue(data)) {
        adjustable.add(node);
      }
    }
    final namesChildren =
        inNamedGroup ||
        named &&
            !data.flagsCollection.scopesRoute &&
            _holdsOnlyAdjustable(node);
    node.visitChildren((child) {
      visit(child, inNamedGroup: namesChildren);
      return true;
    });
  }

  for (final view in tester.binding.renderViews) {
    visit(view.owner!.semanticsOwner!.rootSemanticsNode!, inNamedGroup: false);
  }
  expect(fields, isEmpty, reason: 'text fields with no name');
  expect(
    adjustable,
    isEmpty,
    reason: 'controls to adjust, such as a slider, with no name',
  );
}

bool _isAdjustable(SemanticsData data) =>
    data.hasAction(SemanticsAction.increase) ||
    data.hasAction(SemanticsAction.decrease);

/// Whether every innermost node inside [node] can be adjusted. `Semantics`
/// around a slider makes a node of its own, with the label, above the slider.
bool _holdsOnlyAdjustable(SemanticsNode node) {
  if (!node.hasChildren) {
    return _isAdjustable(node.getSemanticsData());
  }
  var only = true;
  node.visitChildren((child) => only = _holdsOnlyAdjustable(child));
  return only;
}

final _number = RegExp(r'^\p{Nd}+$', unicode: true);
final _nameAndNumber = RegExp(r'\p{L}.* \p{Nd}+$', unicode: true);

/// Whether the value starts with the name, as in the time picker of Material:
/// "Select hours 9", while the values next to it are "8" and "10". An app
/// cannot name those controls in another way.
bool _isNamedByValue(SemanticsData data) =>
    _nameAndNumber.hasMatch(data.value) &&
    [data.increasedValue, data.decreasedValue].every(_number.hasMatch);
