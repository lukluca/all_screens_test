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

void main() {
  group('contrast', () {
    const grey = Color(0xFF777777);

    Future<double> contrastOf(WidgetTester tester, Color color) async {
      await pumpPage(
        tester,
        ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Hello', style: TextStyle(color: color)),
          ),
        ),
      );
      return await renderedContrast(
        tester,
        tester.renderObject(find.text('Hello')),
      );
    }

    testWidgets('is the ratio WCAG gives for the two colours', (tester) async {
      expect(await contrastOf(tester, Colors.black), closeTo(21, 0.01));
      expect(await contrastOf(tester, grey), closeTo(4.48, 0.01));
    });

    testWidgets('is 1 when nothing is drawn', (tester) async {
      expect(await contrastOf(tester, Colors.white), 1);
    });

    Widget field({bool enabled = true, double opacity = 1}) => Container(
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Opacity(
        opacity: opacity,
        child: TextField(
          readOnly: true,
          enabled: enabled,
          decoration: const InputDecoration(
            labelText: 'Code',
            labelStyle: TextStyle(color: Colors.black),
            floatingLabelStyle: TextStyle(color: Color(0xFF707070)),
          ),
        ),
      ),
    );

    testWidgets('accepts a readable label of a read-only field', (
      tester,
    ) async {
      await pumpPage(tester, field());
      await expectFocusedFieldContrast(tester, find.byType(TextField));
    });

    testWidgets('fails on a label that is dimmed with its field', (
      tester,
    ) async {
      await pumpPage(tester, field(opacity: 0.75));
      await expectFails(
        () => expectFocusedFieldContrast(tester, find.byType(TextField)),
        'the contrast of "Code" in the focused field 0',
      );
    });

    testWidgets('skips a field behind something else', (tester) async {
      await pumpPage(
        tester,
        Stack(
          children: [
            field(opacity: 0.3),
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
          ],
        ),
      );
      await expectFocusedFieldContrast(tester, find.byType(TextField));
    });

    testWidgets('skips a field that cannot take focus', (tester) async {
      await pumpPage(tester, field(enabled: false, opacity: 0.3));
      await expectFocusedFieldContrast(tester, find.byType(TextField));
    });
  });

  group('text growth', () {
    testWidgets('fails on a text with a fixed scale', (tester) async {
      await expectFails(
        () => expectTextGrows(
          tester,
          _screen(
            const Column(
              children: [
                Text('Grows'),
                Text('Stuck', textScaler: TextScaler.noScaling),
              ],
            ),
          ),
        ),
        '"Stuck": 14.0 at 1x, 14.0 at 2.0x',
      );
    });

    testWidgets('fails on a text that stops growing too early', (tester) async {
      await expectFails(
        () => expectTextGrows(
          tester,
          _screen(
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: const Text('Clamped'),
            ),
          ),
        ),
        '"Clamped": 14.0 at 1x, 21.0 at 2.0x',
      );
    });

    testWidgets('fails on a text shrunk back by a parent', (tester) async {
      await expectFails(
        () => expectTextGrows(
          tester,
          _screen(
            const SizedBox(
              width: 70,
              height: 14,
              child: FittedBox(child: Text('Hello')),
            ),
          ),
        ),
        '"Hello": 9.8 at 1x, 9.8 at 2.0x',
      );
    });

    testWidgets('accepts a floating label', (tester) async {
      await expectTextGrows(
        tester,
        _screen(
          const TextField(
            decoration: InputDecoration(
              labelText: 'Email',
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
          ),
        ),
      );
    });

    testWidgets('reads the size of a nested span, and leaves icons out', (
      tester,
    ) async {
      await expectTextGrows(
        tester,
        _screen(
          const Column(
            children: [
              Icon(Icons.add),
              Text(' '),
              Text.rich(TextSpan(children: [TextSpan(text: 'Nested')])),
            ],
          ),
        ),
      );
    });
  });

  group('tap targets and names', () {
    testWidgets('fail on a small target', (tester) async {
      await pumpPage(
        tester,
        Center(
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 20, height: 20, child: Text('x')),
          ),
        ),
      );
      await expectFails(
        () => expectLater(tester, meetsGuideline(androidTapTargetGuideline)),
        'tap target size',
      );
    });

    testWidgets('fail on a button with no name', (tester) async {
      await pumpPage(
        tester,
        IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
      );
      await expectFails(
        () => expectScreenReaderNames(tester),
        'semantic label',
      );
    });

    testWidgets('fail on a field with no name', (tester) async {
      await pumpPage(tester, const TextField());
      await expectFails(
        () => expectScreenReaderNames(tester),
        'text fields with no name',
      );
    });

    testWidgets('accept a field with a hint alone', (tester) async {
      await pumpPage(
        tester,
        const TextField(decoration: InputDecoration(hintText: 'Search')),
      );
      await expectScreenReaderNames(tester);
    });
  });

  group('focus in view', () {
    Future<void> openCovered(WidgetTester tester, {required double height}) =>
        pumpPage(
          tester,
          Stack(
            children: [
              SizedBox(width: 200, height: 48, child: button('One')),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: height,
                child: const ColoredBox(color: Colors.red),
              ),
            ],
          ),
        );

    testWidgets('fails on a control under a bar', (tester) async {
      await openCovered(tester, height: 60);
      await expectFails(
        () => expectFocusInView(tester, stopCount: 1),
        'is hidden',
      );
    });

    testWidgets('accepts a control the bar covers in part', (tester) async {
      await openCovered(tester, height: 24);
      await expectFocusInView(tester, stopCount: 1);
    });

    Future<void> openAtBottom(WidgetTester tester, Widget child) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Align(alignment: Alignment.bottomLeft, child: child),
            ),
          ),
        );

    testWidgets('fails on a field behind the keyboard', (tester) async {
      await openAtBottom(tester, const TextField());
      await expectFocusInView(tester, stopCount: 1);
      await expectFails(
        () => expectFocusInView(tester, stopCount: 1, keyboardHeight: 200),
        'is hidden',
      );
    });

    testWidgets('raises no keyboard for a button or a read-only field', (
      tester,
    ) async {
      await openAtBottom(tester, button('One'));
      await expectFocusInView(tester, stopCount: 1, keyboardHeight: 200);
      await openAtBottom(tester, const TextField(readOnly: true));
      await expectFocusInView(tester, stopCount: 1, keyboardHeight: 200);
    });
  });
}
