import 'dart:io';

import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

ScreenCase _screen(Widget body) => ScreenCase(
  'page',
  (tester) => pumpPage(tester, body),
  focusStops: const [],
);

/// Loads the Roboto that comes with Flutter. The default test font draws solid
/// squares, which hide what happens around thin letters.
Future<void> _loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  );
  final bytes = await file.readAsBytes();
  final loader = FontLoader('Roboto')
    ..addFont(Future.syncValue(ByteData.sublistView(bytes)));
  await loader.load();
}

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

    testWidgets('is the same for a text flush with the edge of the window', (
      tester,
    ) async {
      await tester.runAsync(_loadRoboto);
      for (final padding in [20.0, 0.0]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(padding),
                child: const Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    'Hello',
                    style: TextStyle(
                      color: Color(0xFFBBBBBB),
                      fontFamily: 'Roboto',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(
          await renderedContrast(
            tester,
            tester.renderObject(find.text('Hello')),
          ),
          closeTo(1.92, 0.01),
          reason: 'with a padding of $padding',
        );
      }
    });

    testWidgets('does not count transparent pixels as black', (tester) async {
      await tester.runAsync(_loadRoboto);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Text(
              'Hello',
              style: TextStyle(color: Color(0xFFBBBBBB), fontFamily: 'Roboto'),
            ),
          ),
        ),
      );
      expect(
        await renderedContrast(tester, tester.renderObject(find.text('Hello'))),
        1,
      );
    });

    testWidgets('is 1 for a text outside the window', (tester) async {
      await pumpPage(
        tester,
        const Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -500,
              child: Text('Hello', style: TextStyle(color: grey)),
            ),
          ],
        ),
      );
      expect(
        await renderedContrast(tester, tester.renderObject(find.text('Hello'))),
        1,
      );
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

  group('contrast of a value', () {
    Future<TextEditingController> openValue(
      WidgetTester tester,
      Color color, {
      String value = 'Hello',
      bool obscureText = false,
    }) async {
      final controller = TextEditingController(text: value);
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        ColoredBox(
          color: Colors.white,
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            style: TextStyle(color: color),
          ),
        ),
      );
      return controller;
    }

    Future<void> check(WidgetTester tester) =>
        expectFocusedFieldContrast(tester, find.byType(TextField));

    testWidgets('fails on an unreadable value', (tester) async {
      await openValue(tester, const Color(0xFFEEEEEE));
      await expectFails(
        () => check(tester),
        'the contrast of "Hello" in the focused field 0',
      );
    });

    testWidgets('accepts a readable value', (tester) async {
      await openValue(tester, Colors.black);
      await check(tester);
    });

    testWidgets('does not read the cursor or the underline as the text', (
      tester,
    ) async {
      await tester.runAsync(_loadRoboto);
      final controller = TextEditingController(text: '.');
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        ColoredBox(
          color: Colors.white,
          child: TextField(
            controller: controller,
            cursorColor: Colors.black,
            style: const TextStyle(
              color: Color(0xFFEEEEEE),
              fontFamily: 'Roboto',
            ),
          ),
        ),
      );
      await expectFails(() => check(tester), 'the contrast of "."');
    });

    testWidgets('does not read the selection, and leaves it as it was', (
      tester,
    ) async {
      await tester.runAsync(_loadRoboto);
      final controller = TextEditingController(text: 'i');
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        ColoredBox(
          color: Colors.white,
          child: TextField(
            controller: controller,
            style: const TextStyle(color: Colors.black, fontFamily: 'Roboto'),
          ),
        ),
      );
      const selection = TextSelection(baseOffset: 0, extentOffset: 1);
      await tester.showKeyboard(find.byType(TextField));
      controller.selection = selection;
      await tester.pumpAndSettle();
      final editable = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final (color, cursor) = (editable.selectionColor, editable.showCursor);
      expect(color, isNotNull);

      await check(tester);

      expect(controller.selection, selection);
      expect(editable.selectionColor, color);
      expect(editable.showCursor, same(cursor));
    });

    testWidgets('names an obscured value by its dots', (tester) async {
      await openValue(tester, const Color(0xFFEEEEEE), obscureText: true);
      await expectFails(() => check(tester), 'the contrast of "•••••"');
    });

    testWidgets('reads the visible part of a long value', (tester) async {
      final controller = await openValue(
        tester,
        Colors.black,
        value: 'Hello ' * 50,
      );
      await tester.showKeyboard(find.byType(TextField));
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
      await tester.pumpAndSettle();
      await check(tester);
    });

    testWidgets('skips an empty field', (tester) async {
      await openValue(tester, const Color(0xFFEEEEEE), value: '');
      await check(tester);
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
