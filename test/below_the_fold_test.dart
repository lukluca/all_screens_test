import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

ScreenCase _screen(Widget body) => ScreenCase(
  'page',
  (tester) => pumpPage(tester, body),
  focusStops: const [],
);

/// Builds a page that scrolls through some rows.
typedef _Page = Widget Function(List<Widget> rows);

/// A column builds all its rows at once, a list only those near the window.
final Map<String, _Page> _pages = {
  'column': (rows) => SingleChildScrollView(child: Column(children: rows)),
  'list': (rows) => ListView(children: rows),
};

/// [row] below the fold of a [page], with more rows after it.
Widget _below(_Page page, Widget row) => page([
  const SizedBox(height: 1060),
  Center(child: row),
  const SizedBox(height: 1500),
]);

Widget _field({required Color label, String name = 'Code'}) => ColoredBox(
  color: Colors.white,
  child: TextField(
    decoration: InputDecoration(
      labelText: name,
      floatingLabelStyle: TextStyle(color: label),
    ),
  ),
);

/// 140 wide at 1x in the test font.
const _tenLetters = Text(
  'abcdefghij',
  style: TextStyle(fontSize: 14),
  maxLines: 1,
);

/// Whole at 1x, cut at 2x.
const _cutWhenLarger = SizedBox(width: 200, child: _tenLetters);

/// Shows [child] only below a text scale of 1.5.
class _OnlyWhenSmall extends StatelessWidget {
  const _OnlyWhenSmall(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) < 1.5
      ? child
      : const SizedBox.shrink();
}

const _paleGrey = Color(0xFFE0E0E0);

void main() {
  for (final MapEntry(key: name, value: page) in _pages.entries) {
    group('below the fold of a $name, fails on', () {
      testWidgets('an unreadable label', (tester) async {
        setViewport(tester, phonePortrait);
        await pumpPage(tester, _below(page, _field(label: _paleGrey)));
        await expectFails(
          () => expectFocusedFieldContrast(tester, find.byType(TextField)),
          'the contrast of "Code"',
        );
      });

      testWidgets('a text that does not grow', (tester) async {
        setViewport(tester, phonePortrait);
        const text = Text('Stuck', textScaler: TextScaler.noScaling);
        await expectFails(
          () => expectTextGrows(tester, _screen(_below(page, text))),
          '"Stuck": 14.0 at 1x, 14.0 at 2.0x',
        );
      });

      testWidgets('a text that disappears', (tester) async {
        setViewport(tester, phonePortrait);
        await expectFails(
          () => expectTextGrows(
            tester,
            _screen(_below(page, const _OnlyWhenSmall(Text('Notice')))),
          ),
          '"Notice": missing at 2.0x',
        );
      });

      testWidgets('a text cut only when it is larger', (tester) async {
        setViewport(tester, phonePortrait);
        await expectFails(
          () => expectNoNewTruncation(
            tester,
            _screen(_below(page, _cutWhenLarger)),
          ),
          'abcdefghij',
        );
      });

      testWidgets('a widget over the maximum width', (tester) async {
        setViewport(tester, phonePortrait);
        final wide = SizedBox(width: 390, child: button('Wide'));
        await pumpPage(tester, _below(page, wide));
        await expectFails(
          () => expectMaxWidth(tester, find.byType(TextButton), 200),
          'is 390.0 wide',
        );
      });

      testWidgets('an overflow', (tester) async {
        setViewport(tester, phonePortrait);
        const row = Row(children: [SizedBox(width: 900, height: 10)]);
        // The column overflows when it opens, the list when it scrolls.
        final screen = _screen(_below(page, row));
        await screen.open(tester);
        await expectFails(
          () => expectLaidOut(tester, screen, textFields: {TextField}),
          'overflowed by 510 pixels',
        );
      });
    });

    group('below the fold of a $name, a declared control', () {
      /// Opens a page with [row] below the fold, and checks its layout with the
      /// button "Go" and the first row as stops, in this order: the check has
      /// to go down the page, then up again.
      Future<void> check(WidgetTester tester, Widget row) async {
        setViewport(tester, phonePortrait);
        final screen = ScreenCase(
          'page',
          (tester) => pumpPage(
            tester,
            page([
              button('Top'),
              const SizedBox(height: 3000),
              Center(child: row),
              const SizedBox(height: 1500),
            ]),
          ),
          focusStops: [() => find.text('Go'), () => find.text('Top')],
        );
        await screen.open(tester);
        await expectLaidOut(tester, screen, textFields: {TextField});
      }

      testWidgets('is found', (tester) async {
        var taps = 0;
        await check(
          tester,
          TextButton(onPressed: () => taps++, child: const Text('Go')),
        );
        await expectReceivesTap(
          tester,
          find.text('Go'),
          textFields: {TextField},
        );
        await tester.tap(find.text('Go'));
        expect(taps, 1);
      });

      testWidgets('is found by the label of its field', (tester) async {
        await check(tester, _field(label: Colors.black, name: 'Go'));
      });

      testWidgets('fails when it is missing', (tester) async {
        await expectFails(
          () => check(tester, button('Stop')),
          'missing or doubled',
        );
      });

      testWidgets('fails when it is doubled', (tester) async {
        await expectFails(
          () => check(tester, Column(children: [button('Go'), button('Go')])),
          'missing or doubled',
        );
      });

      testWidgets('fails when it is covered', (tester) async {
        await expectFails(
          () => check(
            tester,
            Stack(
              children: [
                button('Go'),
                const Positioned.fill(child: ColoredBox(color: Colors.red)),
              ],
            ),
          ),
          'does not receive a tap',
        );
      });
    });

    testWidgets('a $name with nothing wrong passes', (tester) async {
      setViewport(tester, phonePortrait);
      final screen = _screen(
        page([
          for (var i = 0; i < 30; i++) ...[
            _field(label: Colors.black, name: 'Field $i'),
            Text('Text $i'),
            const Text('Same'),
          ],
        ]),
      );
      await screen.open(tester);
      await expectFocusedFieldContrast(tester, find.byType(TextField));
      await expectMaxWidth(tester, find.byType(TextField), 390);
      await expectLaidOut(tester, screen, textFields: {TextField});
      await expectTextGrows(tester, screen);
      await expectNoNewTruncation(tester, screen);
    });
  }

  group('a text missing at 2x', () {
    const notice = _OnlyWhenSmall(Text('Notice'));

    testWidgets('fails', (tester) async {
      setViewport(tester, phonePortrait);
      await expectFails(
        () => expectTextGrows(tester, _screen(const Center(child: notice))),
        '"Notice": missing at 2.0x',
      );
    });

    testWidgets('is accepted in mayDisappear, as a whole text', (tester) async {
      setViewport(tester, phonePortrait);
      final screen = _screen(const Center(child: notice));
      await expectTextGrows(tester, screen, mayDisappear: {'Notice'});
      await expectFails(
        () => expectTextGrows(tester, screen, mayDisappear: {'Not'}),
        '"Notice": missing at 2.0x',
      );
    });

    testWidgets('is accepted when it is still there once', (tester) async {
      setViewport(tester, phonePortrait);
      await expectTextGrows(
        tester,
        _screen(const Column(children: [notice, Text('Notice')])),
      );
    });

    testWidgets('is accepted when it changes at each opening', (tester) async {
      setViewport(tester, phonePortrait);
      var openings = 0;
      final screen = ScreenCase(
        'time',
        (tester) => pumpPage(tester, Text('Opening ${++openings}')),
        focusStops: const [],
      );
      await expectTextGrows(tester, screen);
      expect(openings, 3);
    });

    testWidgets('is not looked for in an endless list', (tester) async {
      setViewport(tester, phonePortrait);
      await expectTextGrows(
        tester,
        _screen(ListView.builder(itemBuilder: (_, i) => Text('Row $i'))),
      );
    });

    // Rows as tall as the window: the end is reached at 1x only.
    testWidgets('is not looked for in a list that is too long at 2x', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      await expectTextGrows(
        tester,
        _screen(
          ListView.builder(
            itemCount: 40,
            itemBuilder: (context, i) => SizedBox(
              height: MediaQuery.textScalerOf(context).scale(844),
              child: Text('Row $i'),
            ),
          ),
        ),
      );
    });
  });

  for (final MapEntry(key: name, value: page) in _pages.entries) {
    testWidgets('a text of a $name pushed below the fold at 2x is found', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      final screen = _screen(
        page([
          for (var i = 0; i < 30; i++) const Text('Same'),
          const Text('Last'),
          const SizedBox(height: 400),
        ]),
      );
      await screen.open(tester);
      expect(tester.getRect(find.text('Last')).bottom, lessThan(844));
      await expectTextGrows(tester, screen);
    });
  }

  testWidgets('a text cut with an ellipsis at 2x is not missing', (
    tester,
  ) async {
    setViewport(tester, phonePortrait);
    await expectTextGrows(
      tester,
      _screen(
        const SizedBox(
          width: 200,
          child: Text(
            'abcdefghij',
            style: TextStyle(fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  });

  group('a list', () {
    testWidgets('inside a page of a page view has its control found', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      await pumpPage(
        tester,
        PageView(
          children: [
            _below(_pages['list']!, button('One')),
            _below(_pages['list']!, button('Two')),
          ],
        ),
      );
      for (final name in ['Two', 'One']) {
        await expectReceivesTap(
          tester,
          find.text(name),
          textFields: {TextField},
        );
      }
    });

    testWidgets('stays where it was when a control is missing', (tester) async {
      setViewport(tester, phonePortrait);
      final controller = ScrollController(initialScrollOffset: 700);
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        ListView(
          controller: controller,
          children: const [SizedBox(height: 4000)],
        ),
      );
      await expectFails(
        () =>
            expectReceivesTap(tester, find.text('Go'), textFields: {TextField}),
        'missing or doubled',
      );
      expect(controller.offset, 700);
    });

    testWidgets('has each of its fields checked, and stays where it was', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      final controller = ScrollController(initialScrollOffset: 700);
      addTearDown(controller.dispose);
      final focused = <int>{};
      final nodes = [for (var i = 0; i < 40; i++) FocusNode()];
      for (final (i, node) in nodes.indexed) {
        addTearDown(node.dispose);
        node.addListener(() {
          if (node.hasFocus) {
            focused.add(i);
          }
        });
      }
      await pumpPage(
        tester,
        ListView(
          controller: controller,
          children: [
            for (final node in nodes)
              Padding(
                padding: const EdgeInsets.all(30),
                child: TextField(focusNode: node),
              ),
          ],
        ),
      );
      await expectFocusedFieldContrast(tester, find.byType(TextField));
      expect(focused, {for (var i = 0; i < 40; i++) i});
      expect(controller.offset, 700);
    });

    testWidgets('with a progress indicator below the fold has its fields '
        'checked', (tester) async {
      await pumpPage(
        tester,
        ListView(
          children: [
            const SizedBox(height: 2000),
            const Center(child: CircularProgressIndicator()),
            _field(label: _paleGrey),
          ],
        ),
      );
      await expectFails(
        () => expectFocusedFieldContrast(tester, find.byType(TextField)),
        'the contrast of "Code"',
      );
    });

    // The list opens on the row that is always cut at 1x, but not at 2x, where
    // the text above is taller. The row is built again when the list is
    // scrolled from its start: counted twice, it would hide the other one.
    testWidgets('has each text counted once', (tester) async {
      setViewport(tester, phonePortrait);
      final screen = ScreenCase('list', (tester) async {
        final controller = ScrollController(initialScrollOffset: 2400);
        addTearDown(controller.dispose);
        await pumpPage(
          tester,
          ListView(
            controller: controller,
            children: [
              const SizedBox(height: 2000),
              Text('line\n' * 40),
              const Center(child: SizedBox(width: 50, child: _tenLetters)),
              const SizedBox(height: 2000),
              const Center(child: _cutWhenLarger),
              const SizedBox(height: 2000),
            ],
          ),
        );
      }, focusStops: const []);
      await expectFails(
        () => expectNoNewTruncation(tester, screen),
        "['abcdefghij']",
      );
    });

    testWidgets('that shows a match only below the fold has one', (
      tester,
    ) async {
      Future<void> check(Type type) => expectFoundSomewhere(
        tester,
        [_screen(_below(_pages['list']!, const TextField()))],
        finder: () => find.byType(type),
        viewports: const [phonePortrait],
      );
      await check(TextField);
      await expectFails(() => check(SearchBar), 'nothing was checked');
    });
  });
}
