import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/tolerance.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per entry of [titles], from a screen's name to its title:
/// the title starts [top] logical pixels below the window's safe area.
///
/// Every screen needs an entry, or its name in [withoutTitle]: an
/// [ArgumentError] is thrown for a screen in neither or in both, and for a name
/// that is not in [screens].
void testTitlePosition(
  List<ScreenCase> screens, {
  required Map<String, Finder Function()> titles,
  required double top,
  Set<String> withoutTitle = const {},
  TestViewport viewport = phonePortrait,
}) {
  withoutTitle.forEach(screens.named);
  for (final ScreenCase(:name) in screens) {
    if (titles.containsKey(name) == withoutTitle.contains(name)) {
      throw ArgumentError.value(
        name,
        'screens',
        'must be in one of titles and withoutTitle',
      );
    }
  }
  for (final MapEntry(key: name, value: title) in titles.entries) {
    final screen = screens.named(name);
    testWidgets('$name: the title starts below the top bar', (tester) async {
      setViewport(tester, viewport);
      await screen.open(tester);
      expectTitleAt(tester, title(), top);
    });
  }
}

/// Expects the first widget of [title] to start [top] logical pixels below the
/// window's safe area.
void expectTitleAt(WidgetTester tester, Finder title, double top) {
  final safeTop = tester.view.padding.top / tester.view.devicePixelRatio;
  expect(
    tester.getTopLeft(title.first).dy,
    moreOrLessEquals(safeTop + top, epsilon: tolerance),
  );
}
