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

    testWidgets('is the same for a text flush with the edge of the window', (
      tester,
    ) async {
      await tester.runAsync(loadRoboto);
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
      await tester.runAsync(loadRoboto);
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
      await tester.runAsync(loadRoboto);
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
      await tester.runAsync(loadRoboto);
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

    group('of a text with several styles', () {
      const total = TextSpan(text: 'Total ', style: TextStyle(fontSize: 14));
      const inherited = TextSpan(text: 'Total ');

      /// A span that undoes the text scale: always 14 on the screen.
      TextSpan stuck(double scale, [String text = '12']) => TextSpan(
        text: text,
        style: TextStyle(fontSize: 14 / scale),
      );

      ScreenCase screen(List<InlineSpan> Function(double scale) spans) =>
          _screen(
            Builder(
              builder: (context) {
                final scale = MediaQuery.textScalerOf(context).scale(1);
                return Text.rich(TextSpan(children: spans(scale)));
              },
            ),
          );

      const message = '"12" in "Total 12": 14.0 at 1x, 14.0 at 2.0x';
      for (final (name, text, spans) in [
        ('the last', message, (double scale) => [total, stuck(scale)]),
        (
          'the one after an inherited size',
          message,
          (double scale) => [inherited, stuck(scale)],
        ),
        (
          'the first',
          '"12" in "12Total ": 14.0 at 1x, 14.0 at 2.0x',
          (double scale) => [stuck(scale), total],
        ),
        (
          'a nested one',
          message,
          (double scale) => [
            TextSpan(text: 'Total ', children: [stuck(scale)]),
          ],
        ),
        (
          'one split only at the larger size',
          message,
          (double scale) => scale == 1
              ? [const TextSpan(text: 'Total 12')]
              : [inherited, stuck(scale)],
        ),
      ]) {
        testWidgets('fails when $name does not grow', (tester) async {
          await expectFails(() => expectTextGrows(tester, screen(spans)), text);
        });
      }

      testWidgets('names only the part that does not grow', (tester) async {
        final failure = await failureOf(
          () =>
              expectTextGrows(tester, screen((scale) => [total, stuck(scale)])),
        );
        expect(failure, isNot(contains('"Total"')));
      });

      testWidgets('accepts sizes set or inherited that all grow', (
        tester,
      ) async {
        await expectTextGrows(
          tester,
          screen(
            (_) => const [
              inherited,
              TextSpan(
                style: TextStyle(fontSize: 20),
                children: [
                  TextSpan(text: '12'),
                  TextSpan(text: '.50', style: TextStyle(fontSize: 10)),
                ],
              ),
              WidgetSpan(child: Text('EUR')),
            ],
          ),
        );
      });

      testWidgets('accepts the same text shown with other sizes', (
        tester,
      ) async {
        Widget text(double first, double last) => Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Total ',
                style: TextStyle(fontSize: first),
              ),
              TextSpan(
                text: '12',
                style: TextStyle(fontSize: last),
              ),
            ],
          ),
        );
        await expectTextGrows(
          tester,
          _screen(Column(children: [text(14, 20), text(14, 10), text(20, 8)])),
        );
      });

      testWidgets('accepts blank space that does not grow', (tester) async {
        await expectTextGrows(
          tester,
          screen((scale) => [total, stuck(scale, '  '), total]),
        );
      });
    });

    for (final (name, field) in [
      ('text field', _filled('value')),
      ('selectable text', const SelectableText('value', style: _valueStyle)),
      (
        'rich selectable text',
        const SelectableText.rich(TextSpan(text: 'value'), style: _valueStyle),
      ),
    ]) {
      final stuck = MediaQuery.withNoTextScaling(child: field);

      testWidgets('accepts the value of a $name that grows', (tester) async {
        await expectTextGrows(tester, _screen(field));
      });

      testWidgets('fails on the value of a $name that does not grow', (
        tester,
      ) async {
        await expectFails(
          () => expectTextGrows(tester, _screen(stuck)),
          '"value": 20.0 at 1x, 20.0 at 2.0x',
        );
      });

      testWidgets('accepts the value of a $name that may stop growing', (
        tester,
      ) async {
        await expectTextGrows(
          tester,
          _screen(Card(child: stuck)),
          mayStopGrowing: {Card},
        );
      });
    }

    testWidgets('skips the value of an empty or transparent field', (
      tester,
    ) async {
      await expectTextGrows(
        tester,
        _screen(
          MediaQuery.withNoTextScaling(
            child: Column(
              children: [
                _filled(''),
                Opacity(opacity: 0, child: _filled('hidden')),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('fails on the value of a field that disappears', (
      tester,
    ) async {
      await expectFails(
        () => expectTextGrows(
          tester,
          _screen(
            Builder(
              builder: (context) =>
                  MediaQuery.textScalerOf(context).scale(10) > 10
                  ? const SizedBox()
                  : _filled('value'),
            ),
          ),
        ),
        '"value": missing at 2.0x',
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
      await expectFails(() => expectTapTargets(tester), 'tap target size');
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

  group('below the fold', () {
    Widget target(double size) => GestureDetector(
      onTap: () {},
      child: SizedBox(width: size, height: size, child: const Text('x')),
    );
    final noName = IconButton(onPressed: () {}, icon: const Icon(Icons.add));

    Widget down(double top, Widget child, {double bottom = 0}) =>
        SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(top: top, bottom: bottom),
            child: Center(child: child),
          ),
        );

    Future<void> expectSmall(WidgetTester tester) =>
        expectFails(() => expectTapTargets(tester), 'tap target size');
    Future<void> expectNoName(WidgetTester tester) =>
        expectFails(() => expectScreenReaderNames(tester), 'semantic label');

    for (final top in [100.0, 2000.0]) {
      testWidgets('fails on a small target $top down', (tester) async {
        await pumpPage(tester, down(top, target(20), bottom: 10));
        await expectSmall(tester);
      });

      testWidgets('fails on a button with no name $top down', (tester) async {
        await pumpPage(tester, down(top, noName));
        await expectNoName(tester);
      });

      testWidgets('fails on a field with no name $top down', (tester) async {
        await pumpPage(tester, down(top, const TextField()));
        await expectFails(
          () => expectScreenReaderNames(tester),
          'text fields with no name',
        );
      });
    }

    testWidgets('fails on a small target at the end of a page with a bar', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(),
            body: down(2000, target(20), bottom: 10),
          ),
        ),
      );
      await expectSmall(tester);
    });

    // A list merges the tap of a control into its row, here as wide as the
    // window.
    group('in a list with no padding', () {
      Widget list(List<Widget> rows) =>
          ListView(padding: EdgeInsets.zero, children: rows);

      for (final top in [100.0, 2000.0]) {
        testWidgets('fails on a small target $top down', (tester) async {
          setViewport(tester, phonePortrait);
          await pumpPage(
            tester,
            list([
              SizedBox(height: top),
              Center(child: target(20)),
              const SizedBox(height: 10),
            ]),
          );
          await expectFails(
            () => expectTapTargets(tester),
            'but found Size(390.0, 20.0)',
          );
        });
      }

      testWidgets('accepts large rows cut by the window', (tester) async {
        setViewport(tester, phonePortrait);
        await pumpPage(
          tester,
          list([for (var i = 0; i < 60; i++) Center(child: target(48))]),
        );
        await expectTapTargets(tester);
      });

      testWidgets('accepts large rows cut by a bar', (tester) async {
        setViewport(tester, phonePortrait);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(toolbarHeight: 61),
              bottomNavigationBar: const SizedBox(height: 50),
              body: list([
                for (var i = 0; i < 60; i++) Center(child: target(48)),
              ]),
            ),
          ),
        );
        await expectTapTargets(tester);
      });

      // As the README says.
      testWidgets('skips a small first row at the top of the window, and '
          'measures the row, not the control', (tester) async {
        setViewport(tester, phonePortrait);
        await pumpPage(
          tester,
          list([
            Center(child: target(20)),
            SizedBox(height: 48, child: Center(child: target(20))),
            const SizedBox(height: 2000),
          ]),
        );
        await expectTapTargets(tester);
      });
    });

    // Every position cuts some of them, at both ends of the area.
    final large = [for (var i = 0; i < 60; i++) Center(child: target(48))];

    testWidgets('accepts large targets cut by a bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(toolbarHeight: 61),
            bottomNavigationBar: const SizedBox(height: 50),
            body: SingleChildScrollView(child: Column(children: large)),
          ),
        ),
      );
      await expectTapTargets(tester);
    });

    testWidgets('accepts large targets cut by a pinned header', (tester) async {
      await pumpPage(
        tester,
        CustomScrollView(
          slivers: [
            const SliverAppBar(pinned: true, toolbarHeight: 61),
            SliverList.list(children: large),
          ],
        ),
      );
      await expectTapTargets(tester);
    });

    testWidgets('reaches a row that scrolls inside the page', (tester) async {
      await pumpPage(
        tester,
        down(
          2000,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [const SizedBox(width: 3000), noName]),
          ),
        ),
      );
      await expectNoName(tester);
    });

    testWidgets('reaches the second of two areas side by side', (tester) async {
      await pumpPage(
        tester,
        Row(
          children: [
            Expanded(child: down(2000, const Text('Fine'))),
            Expanded(child: down(2000, noName)),
          ],
        ),
      );
      await expectNoName(tester);
    });

    testWidgets('reaches the list of a nested scroll view', (tester) async {
      await pumpPage(
        tester,
        NestedScrollView(
          headerSliverBuilder: (_, _) => [
            const SliverAppBar(expandedHeight: 200),
          ],
          body: ListView(children: [const SizedBox(height: 2000), noName]),
        ),
      );
      await expectNoName(tester);
    });

    testWidgets('reaches every page, and goes back to the first', (
      tester,
    ) async {
      final seen = <int>[];
      Future<void> open(Widget last) => pumpPage(
        tester,
        PageView(
          key: UniqueKey(),
          onPageChanged: seen.add,
          children: [const Text('One'), const Text('Two'), last],
        ),
      );
      await open(const Text('Three'));
      await expectScreenReaderNames(tester);
      expect(seen, [1, 2, 0]);
      expect(find.text('One'), findsOneWidget);

      await open(noName);
      await expectNoName(tester);
    });

    testWidgets('leaves alone an area the user cannot scroll', (tester) async {
      await pumpPage(
        tester,
        PageView(
          physics: const NeverScrollableScrollPhysics(),
          children: [const Text('One'), noName],
        ),
      );
      await expectScreenReaderNames(tester);
    });

    testWidgets('starts before where the page opens, and goes back there', (
      tester,
    ) async {
      final controller = ScrollController(initialScrollOffset: 1500);
      addTearDown(controller.dispose);
      Future<void> open(Widget first) => pumpPage(
        tester,
        ListView(
          controller: controller,
          children: [first, const SizedBox(height: 4000)],
        ),
      );
      await open(const Text('Fine'));
      await expectScreenReaderNames(tester);
      expect(controller.offset, 1500);

      await open(noName);
      await expectNoName(tester);
    });

    testWidgets('stops in an endless list that never settles', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView.builder(
              itemBuilder: (_, i) => i.isEven
                  ? const SizedBox(height: 500)
                  : const Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      );
      await expectScreenReaderNames(tester);
    });

    testWidgets('evaluates another guideline at each position', (tester) async {
      await pumpPage(tester, down(2000, noName));
      await expectFails(
        () => expectTapTargets(tester, guideline: labeledTapTargetGuideline),
        'semantic label',
      );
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

const _valueStyle = TextStyle(fontSize: 20);

/// A text field with [value] in it.
Widget _filled(String value) =>
    TextFormField(initialValue: value, style: _valueStyle);
