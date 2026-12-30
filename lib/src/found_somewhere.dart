import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers one test for the whole list: [finder] matches on at least one of
/// [screens], in at least one of [viewports].
///
/// A check that runs on what a finder matches passes on a screen with no
/// match. That is right for one screen, but on all of them it means that
/// nothing was checked.
void testFoundSomewhere(
  List<ScreenCase> screens, {
  required String description,
  required Finder Function() finder,
  required List<TestViewport> viewports,
}) {
  testWidgets('$description is found on at least one screen', (tester) async {
    await expectFoundSomewhere(
      tester,
      screens,
      finder: finder,
      viewports: viewports,
    );
  });
}

/// Opens [screens] in each of [viewports] until [finder] matches, and fails
/// when it matches on none of them. A screen with no match as it opens is
/// scrolled through.
Future<void> expectFoundSomewhere(
  WidgetTester tester,
  List<ScreenCase> screens, {
  required Finder Function() finder,
  required List<TestViewport> viewports,
}) async {
  // The screens are opened here, not remembered from the other tests, so that
  // the result does not depend on which tests run, or in which order.
  for (final viewport in viewports) {
    setViewport(tester, viewport);
    for (final screen in screens) {
      await openAtScale(tester, screen, 1);
      bool matches() => finder().evaluate().isNotEmpty;
      var found = matches();
      if (!found) {
        await scrollThrough(tester, () async => found = found || matches());
      }
      if (found) {
        return;
      }
    }
  }
  fail(
    'nothing was checked: no screen has a match for '
    '${finder().describeMatch(Plurality.many)}',
  );
}
