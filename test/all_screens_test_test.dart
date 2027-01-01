import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

List<Finder> texts(List<String> labels) => [
  for (final label in labels) find.text(label),
];

void main() {
  final screens = [formScreen, dialogScreen];

  group('screens that pass', () {
    testLayout(screens, textFields: {TextField});
    testLargeText(screens, textFields: {TextField});
    testTruncatedText(screens);
    testTextGrowth(screens);
    testTapTargets(screens);
    testScreenReaderNames(screens);
    testFocusInView(screens);
    testFocusedFieldContrast(screens, textFields: {TextField});
    testKeyboardNavigation(screens);
    testSoftKeyboard(
      [
        FormCase(
          formScreen,
          submit: () => find.widgetWithText(TextButton, 'Submit'),
        ),
      ],
      textFields: {TextField},
    );
    testMaxWidth(
      screens,
      description: 'button',
      finder: () => find.bySubtype<ButtonStyleButton>(),
      maxWidth: 200,
      viewports: const [desktopWindow],
    );
    testTitlePosition(
      screens,
      titles: {'form': () => find.text('Title')},
      withoutTitle: {'dialog'},
      top: 56,
    );
  });

  group('a type or finder', () {
    Future<void> check(WidgetTester tester, Finder Function() finder) =>
        expectFoundSomewhere(
          tester,
          screens,
          finder: finder,
          viewports: const [phonePortrait, desktopWindow],
        );

    testWidgets('that matches on no screen is reported', (tester) async {
      await expectFails(
        () => check(tester, () => find.byType(SearchBar)),
        'nothing was checked',
      );
    });

    testWidgets('may match on one screen alone', (tester) async {
      await check(tester, () => find.byType(TextField));
      await check(tester, () => find.byType(AlertDialog));
    });

    testWidgets('may match in one window alone', (tester) async {
      await check(
        tester,
        () => find.byElementPredicate(
          (element) =>
              element.widget is Scaffold &&
              element.size!.width == desktopWindow.size.width,
        ),
      );
    });
  });

  group('the title check refuses', () {
    void Function() register({
      Set<String> titled = const {'form'},
      Set<String> withoutTitle = const {},
    }) =>
        () => testTitlePosition(
          screens,
          titles: {for (final name in titled) name: () => find.text('Title')},
          withoutTitle: withoutTitle,
          top: 56,
        );

    Matcher refuses(String name) => throwsA(
      isA<ArgumentError>().having((e) => e.invalidValue, 'name', name),
    );

    test('a screen with no title that is not excluded', () {
      expect(register(), refuses('dialog'));
    });

    test('a screen that is both titled and excluded', () {
      expect(register(withoutTitle: {'form', 'dialog'}), refuses('form'));
    });

    test('an excluded name that is not a screen', () {
      expect(register(withoutTitle: {'dialog', 'other'}), refuses('other'));
    });
  });

  group('named', () {
    test('finds the case with that name', () {
      expect(screens.named('dialog'), dialogScreen);
    });

    test('refuses a name with no case, or with two', () {
      expect(() => screens.named('other'), throwsArgumentError);
      expect(() => [formScreen, formScreen].named('form'), throwsArgumentError);
    });
  });

  group('the windows', () {
    test('of the reflow checks include one 320 wide', () {
      for (final viewports in [allViewports, largeTextViewports]) {
        expect(viewports.map((viewport) => viewport.size.width), contains(320));
      }
    });

    test('have one name per size', () {
      final windows = {
        ...allViewports,
        ...largeTextViewports,
        ...softKeyboardViewports,
        ...truncatedTextViewports,
      };
      expect(windows.map((w) => w.name).toSet(), hasLength(windows.length));
      expect(windows.map((w) => w.size).toSet(), hasLength(windows.length));
    });
  });

  group('testEachScreen', () {
    var opened = 0;
    final screen = ScreenCase('counted', (tester) async {
      opened++;
      await pumpPage(tester, const Text('x'));
    }, focusStops: const []);
    setUp(() => opened = 0);

    testEachScreen(
      [screen],
      'is open at the text scale',
      viewports: const [smallestPhonePortrait],
      textScale: 1.5,
      check: (tester, _) async {
        final media = MediaQuery.of(tester.element(find.text('x')));
        expect(media.size, smallestPhonePortrait.size);
        expect(media.textScaler.scale(10), 15);
        expect(opened, 1);
      },
    );

    testEachScreen(
      [screen],
      'is left to the check to open',
      viewports: const [smallestPhonePortrait],
      open: false,
      check: (_, _) async => expect(opened, 0),
    );
  });

  group('the window', () {
    testWidgets('gets the size and the text scale of the test', (tester) async {
      setViewport(tester, phonePortrait);
      setTextScale(tester, 2);
      await pumpPage(tester, const Text('x'));

      final media = MediaQuery.of(tester.element(find.text('x')));
      expect(media.size, phonePortrait.size);
      expect(media.textScaler.scale(10), 20);
    });

    testWidgets('is back to its own size and scale afterwards', (tester) async {
      expect(tester.view.physicalSize, const Size(2400, 1800));
      expect(tester.platformDispatcher.textScaleFactor, 1);
    });
  });

  group('layout fails on', () {
    testWidgets('an overflow', (tester) async {
      final screen = ScreenCase(
        'wide',
        (tester) => pumpPage(
          tester,
          const Row(children: [SizedBox(width: 5000, height: 10)]),
        ),
        focusStops: const [],
      );
      await screen.open(tester);
      await expectFails(
        () => expectLaidOut(tester, screen, textFields: {TextField}),
        'overflowed',
      );
    });

    testWidgets('a missing control', (tester) async {
      await pumpPage(tester, button('One'));
      await expectFails(
        () => expectReceivesTap(
          tester,
          find.text('Two'),
          textFields: {TextField},
        ),
        'missing or doubled',
      );
    });

    testWidgets('a covered control', (tester) async {
      await pumpPage(
        tester,
        Stack(
          children: [
            button('One'),
            const Positioned.fill(child: ColoredBox(color: Colors.red)),
          ],
        ),
      );
      await expectFails(
        () => expectReceivesTap(
          tester,
          find.text('One'),
          textFields: {TextField},
        ),
        'does not receive a tap',
      );
    });

    testWidgets('a widget over the maximum width', (tester) async {
      await pumpPage(tester, const SizedBox(width: 201, child: Text('x')));
      await expectFails(
        () => expectMaxWidth(tester, find.byType(SizedBox).first, 200),
        'wide',
      );
    });
  });

  group('truncated text', () {
    ScreenCase textScreen(Widget child, {double width = 200}) => ScreenCase(
      'text',
      (tester) => pumpPage(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
      focusStops: const [],
    );

    // Ten characters of the test font are 140 wide at 1x, 280 at 2x.
    const style = TextStyle(fontSize: 14);
    const oneLine = Text(
      'abcdefghij',
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    testWidgets('fails on a text cut only when it is larger', (tester) async {
      await expectFails(
        () => expectNoNewTruncation(tester, textScreen(oneLine)),
        'abcdefghij',
      );
    });

    testWidgets('fails on a text cut without an ellipsis', (tester) async {
      await expectFails(
        () => expectNoNewTruncation(
          tester,
          textScreen(const Text('ab cd ef gh', style: style, maxLines: 1)),
        ),
        'ab cd ef gh',
      );
    });

    testWidgets('fails on the label of an empty field', (tester) async {
      await expectFails(
        () => expectNoNewTruncation(
          tester,
          textScreen(
            width: 300,
            const TextField(
              decoration: InputDecoration(labelText: 'Repeat password'),
            ),
          ),
        ),
        'Repeat password',
      );
    });

    testWidgets('counts a second copy that is cut only when larger', (
      tester,
    ) async {
      await expectFails(
        () => expectNoNewTruncation(
          tester,
          textScreen(
            const Column(
              children: [
                SizedBox(width: 50, child: oneLine),
                oneLine,
              ],
            ),
          ),
        ),
        'abcdefghij',
      );
    });

    testWidgets('accepts a text that is cut at 1x too', (tester) async {
      final screen = textScreen(oneLine, width: 100);
      await expectNoNewTruncation(tester, screen);
      expect(await truncatedTexts(tester), ['abcdefghij']);
    });

    testWidgets('accepts a text that wraps', (tester) async {
      await expectNoNewTruncation(
        tester,
        textScreen(const Text('abc def ghi jkl', style: style)),
      );
    });

    // A line of this style is 20 high at 1x, 40 at 2x.
    const sentence = 'abc def ghi jkl mno pqr';
    final cutByTheBox = <String, (String, Widget)>{
      'a sentence by a fixed height': (
        sentence,
        const SizedBox(height: 40, child: Text(sentence, style: style)),
      ),
      'one line by a fixed height': (
        'abcde',
        const SizedBox(height: 24, child: Text('abcde', style: style)),
      ),
      'one line by the width, with softWrap: false': (
        'abcdefghij',
        const Text('abcdefghij', style: style, softWrap: false),
      ),
      'one line that fades, with softWrap: false': (
        'abcdefghij',
        const Text(
          'abcdefghij',
          style: style,
          softWrap: false,
          overflow: TextOverflow.fade,
        ),
      ),
      'an ellipsis with no maxLines': (
        'abcdefghij',
        const Text(
          'abcdefghij',
          style: style,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    };
    for (final MapEntry(key: name, value: (text, child))
        in cutByTheBox.entries) {
      testWidgets('fails at 2x only on a text cut: $name', (tester) async {
        final screen = textScreen(child);
        await expectFails(() => expectNoNewTruncation(tester, screen), text);
        expect(await truncatedTexts(tester), [text]);

        await openAtScale(tester, screen, 1);
        expect(await truncatedTexts(tester), isEmpty);
      });
    }

    testWidgets('accepts texts cut by their box at 1x too', (tester) async {
      await expectNoNewTruncation(
        tester,
        textScreen(
          const Column(
            children: [
              SizedBox(height: 8, child: Text('abc', style: style)),
              SizedBox(
                width: 50,
                child: Text('abcdefghij', style: style, softWrap: false),
              ),
            ],
          ),
        ),
      );
      expect(await truncatedTexts(tester), ['abc', 'abcdefghij']);
    });

    testWidgets('accepts a text that fits its box exactly at 2x', (
      tester,
    ) async {
      await expectNoNewTruncation(
        tester,
        textScreen(
          const SizedBox(
            width: 280,
            height: 28,
            child: Text(
              'abcdefghij',
              style: TextStyle(fontSize: 14, height: 1, letterSpacing: 0),
              softWrap: false,
            ),
          ),
          width: 280,
        ),
      );
    });

    testWidgets('accepts a text drawn outside its box', (tester) async {
      await expectNoNewTruncation(
        tester,
        textScreen(
          const SizedBox(
            height: 24,
            child: Text('abcde', style: style, overflow: TextOverflow.visible),
          ),
        ),
      );
    });

    testWidgets('accepts an empty text in a small box', (tester) async {
      await expectNoNewTruncation(
        tester,
        textScreen(const SizedBox(height: 24, child: Text('', style: style))),
      );
    });
  });

  group('keyboard navigation fails on', () {
    Future<void> openThree(WidgetTester tester) => pumpPage(
      tester,
      Column(children: [button('One'), button('Two'), button('Three')]),
    );

    testWidgets('stops in another order', (tester) async {
      await openThree(tester);
      final stops = texts(['One', 'Three', 'Two']);
      await expectFails(
        () => expectTabOrder(tester, stops),
        'from stop 0 (widget with text "One"), Tab went to '
        'stop 2 (widget with text "Two") instead of '
        'stop 1 (widget with text "Three")',
      );
      await expectFails(
        () => expectReverseTabOrder(tester, stops),
        'Shift+Tab did not step to the previous stop: from stop',
      );
    });

    testWidgets('a control that is not a declared stop', (tester) async {
      await openThree(tester);
      final stops = texts(['One', 'Two']);
      await expectFails(() => expectTabOrder(tester, stops), 'unknown control');
      await expectFails(
        () => expectReverseTabOrder(tester, stops),
        'left the screen',
      );
    });

    testWidgets('an undeclared control around the only stop', (tester) async {
      await pumpPage(
        tester,
        InkWell(
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: button('One'),
          ),
        ),
      );
      final stops = texts(['One']);
      await expectFails(
        () => expectTabOrder(tester, stops),
        'undeclared control',
      );
      await expectFails(
        () => expectReverseTabOrder(tester, stops),
        'undeclared control',
      );
    });

    testWidgets('a stop Tab does not reach', (tester) async {
      await pumpPage(
        tester,
        Column(
          children: [
            button('One'),
            ExcludeFocus(child: button('Two')),
          ],
        ),
      );
      final stops = texts(['One', 'Two']);
      const unreached = 'never reached:\n- stop 1 (widget with text "Two")';
      for (final (key, check) in [
        ('Tab', () => expectTabOrder(tester, stops)),
        ('Shift+Tab', () => expectReverseTabOrder(tester, stops)),
        ('Tab', () => focusStop(tester, stops, 1)),
      ]) {
        final message = await failureOf(check);
        expect(message, '$key $unreached');
      }
    });

    group('a stop across a large gap of a lazy list', () {
      const hint = 'Tab cannot go across a large gap';

      Future<void> openGap(
        WidgetTester tester, {
        required double gap,
        bool grouped = false,
        bool lazy = true,
        bool excluded = false,
      }) {
        final children = [
          button('First'),
          SizedBox(height: gap),
          ExcludeFocus(excluding: excluded, child: button('Second')),
        ];
        final list = lazy
            ? ListView(children: children)
            : SingleChildScrollView(child: Column(children: children));
        return pumpPage(
          tester,
          Column(
            children: [
              Expanded(
                child: grouped ? FocusTraversalGroup(child: list) : list,
              ),
              button('Fixed'),
            ],
          ),
        );
      }

      for (final (name, grouped) in [
        ('', false),
        (', in a FocusTraversalGroup', true),
      ]) {
        testWidgets('names it and says it was not found$name', (tester) async {
          setViewport(tester, phonePortrait);
          final stops = texts(['First', 'Second', 'Fixed']);
          for (final (key, check) in [
            ('Tab', () => expectTabOrder(tester, stops)),
            ('Shift+Tab', () => expectReverseTabOrder(tester, stops)),
            ('Tab', () => focusStop(tester, stops, 1)),
          ]) {
            await pumpPage(tester, const SizedBox());
            await openGap(tester, gap: 2000, grouped: grouped);
            final message = await failureOf(check);
            expect(
              message,
              startsWith(
                '$key never reached:\n'
                '- stop 1 (widget with text "Second"), which was not found\n',
              ),
            );
            expect(message, contains(hint));
          }
        });
      }

      testWidgets('is reached when the list builds everything', (tester) async {
        setViewport(tester, phonePortrait);
        final stops = texts(['First', 'Second', 'Fixed']);
        await openGap(tester, gap: 2000, lazy: false, grouped: true);
        await expectTabOrder(tester, stops);
        await expectReverseTabOrder(tester, stops);
      });

      testWidgets('does not blame the list for a control that is built below '
          'the fold', (tester) async {
        setViewport(tester, phonePortrait);
        final stops = texts(['First', 'Second', 'Fixed']);
        final height = phonePortrait.size.height;
        await openGap(tester, gap: height, excluded: true);
        expect(find.text('Second'), findsNothing);
        expect(find.text('Second', skipOffstage: false), findsOne);
        final message = await failureOf(() => expectTabOrder(tester, stops));
        expect(
          message,
          'Tab never reached:\n- stop 1 (widget with text "Second")',
        );
      });
    });

    testWidgets('a control that does not show its focus', (tester) async {
      await openThree(tester);
      await expectFails(
        () => expectFocusShown(tester, stopCount: 3, showsFocus: (_) => false),
        'Tab 0',
      );
    });

    testWidgets('a modal that is not on the screen', (tester) async {
      await pumpPage(tester, const Text('Splash'));
      await expectFails(
        () => expectFocusStaysIn(tester, AlertDialog),
        'no AlertDialog is on the screen',
      );
    });

    testWidgets('focus that leaves a bottom sheet', (tester) async {
      await pumpPage(
        tester,
        Builder(
          builder: (context) => TextButton(
            // Not a modal sheet: the page behind it can still take focus.
            onPressed: () => showBottomSheet(
              context: context,
              builder: (_) => button('Share'),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOne);
      await expectFails(
        () => expectFocusStaysIn(tester, BottomSheet),
        'outside the dialog',
      );
    });
  });

  group('modals of two kinds in one list', () {
    testKeyboardNavigation([dialogScreen, sheetScreen]);

    testWidgets('are not checked against the type of each other', (
      tester,
    ) async {
      await sheetScreen.open(tester);
      await expectFails(
        () => expectFocusStaysIn(tester, dialogScreen.modal!),
        'no AlertDialog is on the screen',
      );
    });
  });

  group('a screen with no focus stops', () {
    testKeyboardNavigation([
      ScreenCase(
        'splash',
        (tester) => pumpPage(tester, const Text('Splash')),
        focusStops: const [],
      ),
      ScreenCase('loading dialog', modal: AlertDialog, (tester) async {
        await dialogScreen.open(tester);
        await tester.tap(find.text('No'));
        await tester.pumpAndSettle();
        showDialog<void>(
          context: tester.element(find.text('Open')),
          builder: (_) => const AlertDialog(title: Text('Loading')),
        );
        await tester.pumpAndSettle();
      }, focusStops: const []),
    ]);

    testWidgets('fails when Tab reaches a control', (tester) async {
      await pumpPage(tester, button('One'));
      await expectFails(() => expectTabOrder(tester, []), 'Tab reached');
      await expectFails(
        () => expectReverseTabOrder(tester, []),
        'Shift+Tab reached',
      );
    });
  });

  group('a lazy list', () {
    // The largest window builds 31 items at most: a few more, and some are
    // always missing. The one at `unbuilt` is not built when the list opens.
    const long = 36;
    const unbuilt = 28;
    List<String> items(int count) => [
      for (var i = 0; i < count; i++) 'Item $i',
    ];
    Widget list(int count) => ListView.builder(
      itemCount: count,
      itemBuilder: (_, i) => button('Item $i'),
    );

    testKeyboardNavigation([
      for (final count in [20, long])
        ScreenCase(
          '$count items',
          (tester) => pumpPage(tester, list(count)),
          focusStops: [for (final item in items(count)) () => find.text(item)],
        ),
      ScreenCase(
        '$long items between two buttons',
        (tester) => pumpPage(
          tester,
          Column(
            children: [
              button('Top'),
              // Without a group, Flutter mixes the items scrolled out of view
              // with the button above them.
              Expanded(child: FocusTraversalGroup(child: list(long))),
              button('Bottom'),
            ],
          ),
        ),
        focusStops: [
          for (final label in ['Top', ...items(long), 'Bottom'])
            () => find.text(label),
        ],
      ),
    ]);

    testWidgets('fails on an item that is not declared', (tester) async {
      final stops = texts(items(long)..removeAt(unbuilt));
      await pumpPage(tester, list(long));
      await expectFails(() => expectTabOrder(tester, stops), 'unknown control');
      await pumpPage(tester, const SizedBox());
      await pumpPage(tester, list(long));
      await expectFails(
        () => expectReverseTabOrder(tester, stops),
        'left the screen',
      );
    });

    testWidgets('fails on items in another order', (tester) async {
      final labels = items(long);
      labels.insert(unbuilt, labels.removeAt(unbuilt + 1));
      await pumpPage(tester, list(long));
      await expectFails(
        () => expectTabOrder(tester, texts(labels)),
        'instead of stop $unbuilt (widget with text "Item ${unbuilt + 1}")',
      );
      await pumpPage(tester, const SizedBox());
      await pumpPage(tester, list(long));
      await expectFails(
        () => expectReverseTabOrder(tester, texts(labels)),
        'previous stop',
      );
    });
  });

  testWidgets('focusStop moves focus to the stop it is given', (tester) async {
    await formScreen.open(tester);
    await focusStop(tester, formScreen.finders, 2);
    expect(focusedStop(tester, formScreen.finders), 2);
  });

  testWidgets('focusedStop prefers the stop closest in size', (tester) async {
    await pumpPage(
      tester,
      Focus(
        autofocus: true,
        child: SizedBox(
          key: const Key('document'),
          width: 400,
          height: 400,
          child: Center(child: button('Inside')),
        ),
      ),
    );
    final stops = [find.text('Inside'), find.byKey(const Key('document'))];
    expect(focusedStop(tester, stops), 1);
  });

  group('the on-screen keyboard check fails on', () {
    testWidgets('a form that does not make room for it', (tester) async {
      final visible = raiseSoftKeyboard(tester, 200);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [const TextField(), button('Submit')],
              ),
            ),
          ),
        ),
      );
      await expectFails(
        () => expectFieldsAbove(
          tester,
          find.byType(TextField),
          visible,
          typedText: 'a',
        ),
        'field 0 is at',
      );
      await expectFails(
        () => expectScrollsInto(tester, find.text('Submit'), visible),
        'the submit button is at',
      );
    });

    testWidgets('a form with no field', (tester) async {
      final visible = raiseSoftKeyboard(tester, 200);
      await pumpPage(tester, button('Submit'));
      await expectFails(
        () => expectFieldsAbove(
          tester,
          find.byType(TextField),
          visible,
          typedText: 'a',
        ),
        'no text field',
      );
    });
  });

  group('the on-screen keyboard check, in a lazy list,', () {
    const gap = SizedBox(height: 1500);
    const email = TextField(decoration: InputDecoration(labelText: 'Email'));

    /// Goes under the keyboard once it has focus.
    const jumpingField = _JumpsDown(child: TextField());

    Future<Rect> open(WidgetTester tester, List<Widget> children) async {
      setViewport(tester, phonePortrait);
      final visible = raiseSoftKeyboard(tester, 200);
      await pumpPage(tester, ListView(children: children));
      return visible;
    }

    Future<void> checkFields(WidgetTester tester, Rect visible) =>
        expectFieldsAbove(
          tester,
          find.byType(TextField),
          visible,
          typedText: 'a',
        );

    testWidgets('reaches a submit button below the fold', (tester) async {
      final visible = await open(tester, [email, gap, button('Submit')]);
      expect(find.text('Submit'), findsNothing);
      await expectScrollsInto(
        tester,
        find.widgetWithText(TextButton, 'Submit'),
        visible,
      );
    });

    testWidgets('fails when there is no submit button', (tester) async {
      final visible = await open(tester, [email, gap, button('Cancel')]);
      await expectFails(
        () => expectScrollsInto(tester, find.text('Submit'), visible),
        'Found 0 widgets',
      );
    });

    testWidgets('types into every field', (tester) async {
      final typedInto = <String>{};
      Widget field(String name) => TextField(
        decoration: InputDecoration(labelText: name),
        onChanged: (_) => typedInto.add(name),
      );
      // Close together, then far apart: typing into a field makes others leave
      // the list.
      final names = [for (var i = 0; i < 30; i++) 'field $i'];
      final visible = await open(tester, [
        for (final name in names) field(name),
        gap,
        field('last'),
        gap,
      ]);
      await checkFields(tester, visible);
      expect(typedInto, {...names, 'last'});
    });

    testWidgets('fails on a field below the fold that the keyboard covers', (
      tester,
    ) async {
      final visible = await open(tester, [email, gap, jumpingField]);
      await expectFails(() => checkFields(tester, visible), 'is at');
    });

    testWidgets('finds a form whose only field is below the fold', (
      tester,
    ) async {
      final visible = await open(tester, [gap, email]);
      await checkFields(tester, visible);
    });
  });

  testWidgets('a submit button half under the keyboard is reported', (
    tester,
  ) async {
    setViewport(tester, phonePortrait);
    final visible = raiseSoftKeyboard(tester, 200);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              Positioned(
                bottom: 164,
                height: 100,
                width: 200,
                child: button('Submit'),
              ),
            ],
          ),
        ),
      ),
    );
    // The label alone is above the keyboard: FormCase asks for the button.
    await expectScrollsInto(tester, find.text('Submit'), visible);
    await expectFails(
      () => expectScrollsInto(
        tester,
        find.widgetWithText(TextButton, 'Submit'),
        visible,
      ),
      'the submit button is at',
    );
  });

  testWidgets('the title check counts from the safe area', (tester) async {
    tester.view.padding = FakeViewPadding(
      top: 20 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    await pumpPage(
      tester,
      const SafeArea(
        child: Padding(padding: EdgeInsets.only(top: 56), child: Text('T')),
      ),
    );
    expectTitleAt(tester, find.text('T'), 56);
    await expectFails(
      () async => expectTitleAt(tester, find.text('T'), 57),
      'Expected',
    );
  });

  testWidgets('the title check accepts a rounding error, not half a pixel', (
    tester,
  ) async {
    await pumpPage(
      tester,
      const Column(
        children: [SizedBox(height: 0.1), SizedBox(height: 0.2), Text('T')],
      ),
    );
    final title = find.text('T');
    expect(tester.getTopLeft(title).dy, isNot(0.3));
    expectTitleAt(tester, title, 0.3);
    for (final top in [-0.2, 0.8]) {
      await expectFails(
        () async => expectTitleAt(tester, title, top),
        'Expected',
      );
    }
  });
}

/// Moves [child] far down once it has focus.
class _JumpsDown extends StatefulWidget {
  const _JumpsDown({required this.child});

  final Widget child;

  @override
  State<_JumpsDown> createState() => _JumpsDownState();
}

class _JumpsDownState extends State<_JumpsDown> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: Transform.translate(
      offset: Offset(0, _focused ? 700 : 0),
      child: widget.child,
    ),
  );
}
