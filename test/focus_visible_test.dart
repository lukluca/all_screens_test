import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

const _same = 'drawn the same with and without focus';

/// A control that draws [builder], given whether it has focus.
class _Control extends StatefulWidget {
  const _Control(this.builder);

  final Widget Function({required bool focused}) builder;

  @override
  State<_Control> createState() => _ControlState();
}

class _ControlState extends State<_Control> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: widget.builder(focused: _focused),
  );
}

Widget _box(Color border) => Container(
  width: 100,
  height: 50,
  decoration: BoxDecoration(border: Border.all(color: border, width: 2)),
);

void main() {
  testWidgets('accepts a border drawn on focus', (tester) async {
    await pumpPage(
      tester,
      _Control(
        ({required focused}) => _box(focused ? Colors.blue : Colors.white),
      ),
    );
    await expectFocusVisible(tester, stopCount: 1);
  });

  testWidgets('fails on a border drawn with and without focus', (tester) async {
    await pumpPage(tester, _Control(({required focused}) => _box(Colors.blue)));
    await expectFails(() => expectFocusVisible(tester, stopCount: 1), _same);
  });

  testWidgets('fails on the one button that draws no focus', (tester) async {
    await pumpPage(
      tester,
      Column(
        children: [
          button('One'),
          TextButton(
            style: const ButtonStyle(
              overlayColor: WidgetStatePropertyAll(Colors.transparent),
            ),
            onPressed: () {},
            child: const Text('Two'),
          ),
        ],
      ),
    );
    await expectFails(() => expectFocusVisible(tester, stopCount: 2), 'Tab 1');
  });

  testWidgets('fails on a change far from the control', (tester) async {
    await pumpPage(
      tester,
      _Control(
        ({required focused}) => Stack(
          clipBehavior: Clip.none,
          children: [
            // The control is as large as the first box; the second overflows.
            _box(Colors.blue),
            Positioned(
              top: 200,
              child: _box(focused ? Colors.blue : Colors.white),
            ),
          ],
        ),
      ),
    );
    await expectFails(() => expectFocusVisible(tester, stopCount: 1), _same);
  });

  group('a field with no decoration', () {
    for (final showCursor in [true, false]) {
      testWidgets('and ${showCursor ? 'a' : 'no'} cursor', (tester) async {
        await pumpPage(
          tester,
          TextField(decoration: null, showCursor: showCursor),
        );
        Future<void> check() => expectFocusVisible(tester, stopCount: 1);
        await (showCursor ? check() : expectFails(check, _same));
      });
    }
  });

  testWidgets('accepts a field that only changes its border', (tester) async {
    await pumpPage(
      tester,
      const TextField(
        showCursor: false,
        decoration: InputDecoration(border: OutlineInputBorder()),
      ),
    );
    await expectFocusVisible(tester, stopCount: 1);
  });

  for (final (name, indicator) in [
    ('circular', const CircularProgressIndicator()),
    ('linear', const LinearProgressIndicator()),
  ]) {
    group('right above a $name progress indicator', () {
      // Not pumpPage, which waits for the animations to end.
      Future<void> pumpAbove(WidgetTester tester, Widget control) =>
          tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: Column(children: [control, indicator])),
            ),
          );

      for (final start in [0, 130, 470, 910, 1490]) {
        testWidgets('fails on a control that draws no focus, '
            'from $start ms', (tester) async {
          await pumpAbove(
            tester,
            _Control(({required focused}) => _box(Colors.blue)),
          );
          await tester.pump(Duration(milliseconds: start));
          await expectFails(
            () => expectFocusVisible(tester, stopCount: 1),
            _same,
          );
        });
      }

      testWidgets('accepts a button', (tester) async {
        await pumpAbove(tester, button('One'));
        await expectFocusVisible(tester, stopCount: 1);
      });

      testWidgets('accepts a field that only shows its cursor', (tester) async {
        await pumpAbove(tester, const TextField(decoration: null));
        await expectFocusVisible(tester, stopCount: 1);
      });
    });
  }

  testWidgets('goes on from the control it compared', (tester) async {
    await pumpPage(
      tester,
      Column(children: [button('One'), button('Two'), button('Three')]),
    );
    await expectFocusVisible(tester, stopCount: 2);
    await pressTab(tester);
    expect(focusedStop(tester, [find.text('Three')]), 0);
  });

  testWidgets('fails when Tab reaches no control', (tester) async {
    await pumpPage(tester, const Text('Splash'));
    await expectFails(
      () => expectFocusVisible(tester, stopCount: 1),
      'reached no control',
    );
  });
}
