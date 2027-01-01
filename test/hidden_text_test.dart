import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

/// Draws its child, or only keeps its room.
typedef _Hide = Widget Function(Widget child, {required bool shown});

Widget _inSlivers(Widget sliver) => CustomScrollView(slivers: [sliver]);

final _ways = <String, _Hide>{
  'Opacity': (child, {required shown}) =>
      Opacity(opacity: shown ? 1 : 0, child: child),
  'AnimatedOpacity': (child, {required shown}) => AnimatedOpacity(
    opacity: shown ? 1 : 0,
    duration: const Duration(milliseconds: 100),
    child: child,
  ),
  'Visibility': (child, {required shown}) =>
      Visibility.maintain(visible: shown, child: child),
  'SliverOpacity': (child, {required shown}) => _inSlivers(
    SliverOpacity(
      opacity: shown ? 1 : 0,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'SliverAnimatedOpacity': (child, {required shown}) => _inSlivers(
    SliverAnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: const Duration(milliseconds: 100),
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
  'SliverVisibility': (child, {required shown}) => _inSlivers(
    SliverVisibility.maintain(
      visible: shown,
      sliver: SliverToBoxAdapter(child: child),
    ),
  ),
};

ScreenCase _screen(Widget child) => ScreenCase(
  'text',
  (tester) => pumpPage(tester, child),
  focusStops: const [],
);

/// One line at 1x, cut at 2x.
const _cut = Align(
  alignment: Alignment.topLeft,
  child: SizedBox(
    width: 200,
    height: 24,
    child: Text('Error', style: TextStyle(fontSize: 14)),
  ),
);

const _stuck = Text('Error', textScaler: TextScaler.noScaling);

void main() {
  for (final MapEntry(key: name, value: hide) in _ways.entries) {
    group('a text in $name', () {
      testWidgets('may be cut while hidden', (tester) async {
        await expectNoNewTruncation(tester, _screen(hide(_cut, shown: false)));
        expect(await truncatedTexts(tester), isEmpty);
      });

      testWidgets('may not be cut once shown', (tester) async {
        await expectFails(
          () => expectNoNewTruncation(tester, _screen(hide(_cut, shown: true))),
          'Error',
        );
        expect(await truncatedTexts(tester), ['Error']);
      });

      testWidgets('may not grow while hidden', (tester) async {
        await expectTextGrows(tester, _screen(hide(_stuck, shown: false)));
      });

      testWidgets('must grow once shown', (tester) async {
        await expectFails(
          () => expectTextGrows(tester, _screen(hide(_stuck, shown: true))),
          '"Error": 14.0 at 1x, 14.0 at 2.0x',
        );
      });
    });
  }

  testWidgets('the replacement of a hidden widget is checked', (tester) async {
    await expectFails(
      () => expectTextGrows(
        tester,
        _screen(
          const Visibility(
            visible: false,
            replacement: _stuck,
            child: SizedBox(),
          ),
        ),
      ),
      '"Error"',
    );
  });

  testWidgets('what a hidden widget shows in an overlay is checked', (
    tester,
  ) async {
    await expectFails(
      () => expectTextGrows(
        tester,
        ScreenCase(
          'overlay',
          (tester) => pumpPage(
            tester,
            Visibility.maintain(
              visible: false,
              child: OverlayPortal(
                controller: OverlayPortalController()..show(),
                overlayChildBuilder: (_) => const Center(child: _stuck),
              ),
            ),
          ),
          focusStops: const [],
        ),
      ),
      '"Error"',
    );
  });

  group('the contrast of a focused field', () {
    const faint = TextStyle(color: Color(0xFFEEEEEE));

    Widget field(_Hide hide, {required bool shown}) => ColoredBox(
      color: Colors.white,
      child: TextField(
        decoration: InputDecoration(
          helper: hide(const Text('Error', style: faint), shown: shown),
        ),
      ),
    );

    for (final name in ['Opacity', 'Visibility']) {
      testWidgets('skips a text hidden with $name', (tester) async {
        await pumpPage(tester, field(_ways[name]!, shown: false));
        await expectFocusedFieldContrast(tester, find.byType(TextField));
      });

      testWidgets('reads a text shown with $name', (tester) async {
        await pumpPage(tester, field(_ways[name]!, shown: true));
        await expectFails(
          () => expectFocusedFieldContrast(tester, find.byType(TextField)),
          'the contrast of "Error"',
        );
      });
    }

    for (final opacity in [0.0, 1.0]) {
      testWidgets('with an opacity of $opacity', (tester) async {
        final controller = TextEditingController(text: 'value');
        addTearDown(controller.dispose);
        await pumpPage(
          tester,
          ColoredBox(
            color: Colors.white,
            child: Opacity(
              opacity: opacity,
              child: TextField(controller: controller, style: faint),
            ),
          ),
        );
        Future<void> check() =>
            expectFocusedFieldContrast(tester, find.byType(TextField));
        await (opacity == 0
            ? check()
            : expectFails(check, 'the contrast of "value"'));
      });
    }
  });
}
