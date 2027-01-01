import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

void _nothing() {}

Widget _tapOnly(String label) =>
    GestureDetector(onTap: _nothing, child: Text(label));

/// A page with the button "Open", which opens something over it.
Future<void> _openOver(
  WidgetTester tester,
  void Function(BuildContext context) open,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        drawer: Drawer(child: button('Inside')),
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => open(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

/// What opens over a page, with its content inside.
final Map<String, void Function(BuildContext, Widget content)> _modals = {
  'dialog': (context, content) => showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(content: content),
  ),
  'Cupertino dialog': (context, content) => showCupertinoDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => Center(child: Material(child: content)),
  ),
  'bottom sheet with a drag handle': (context, content) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => content,
      ),
};

void main() {
  group('fails on', () {
    testWidgets('a GestureDetector between two buttons', (tester) async {
      await pumpPage(
        tester,
        Column(children: [button('A'), _tapOnly('Delete'), button('B')]),
      );
      // The order of the declared controls is right.
      await expectTabOrder(tester, [find.text('A'), find.text('B')]);
      await expectFails(() => expectNoTapOnlyControl(tester), '"Delete", ');
    });

    testWidgets('each one of several', (tester) async {
      await pumpPage(
        tester,
        Column(children: [_tapOnly('Delete'), _tapOnly('Copy')]),
      );
      final message = await failureOf(() => expectNoTapOnlyControl(tester));
      expect(message, allOf(contains('"Delete"'), contains('"Copy"')));
    });

    testWidgets('one with no name, with its place', (tester) async {
      await pumpPage(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: GestureDetector(
            onTap: _nothing,
            child: const SizedBox(width: 50, height: 40),
          ),
        ),
      );
      await expectFails(
        () => expectNoTapOnlyControl(tester),
        '"no name", 50x40 at (0, 0)',
      );
    });

    testWidgets('an InkWell that cannot take focus', (tester) async {
      await pumpPage(
        tester,
        const InkWell(
          onTap: _nothing,
          canRequestFocus: false,
          child: Text('Delete'),
        ),
      );
      await expectFails(() => expectNoTapOnlyControl(tester), '"Delete"');
    });

    for (final MapEntry(key: name, value: control) in {
      'button': button('Delete'),
      'InkWell': const InkWell(onTap: _nothing, child: Text('Delete')),
      'text field': const TextField(
        decoration: InputDecoration(labelText: 'Delete'),
      ),
    }.entries) {
      testWidgets('a $name inside an ExcludeFocus, and no other', (
        tester,
      ) async {
        await pumpPage(
          tester,
          Column(
            children: [
              ExcludeFocus(child: control),
              button('Copy'),
            ],
          ),
        );
        final message = await failureOf(() => expectNoTapOnlyControl(tester));
        expect(message, contains('"Delete"'));
        expect(message, isNot(contains('"Copy"')));
      });
    }

    testWidgets('a button once an ExcludeFocus starts to exclude it', (
      tester,
    ) async {
      Future<void> open({required bool excluding}) => pumpPage(
        tester,
        ExcludeFocus(excluding: excluding, child: button('Delete')),
      );
      await open(excluding: false);
      await expectNoTapOnlyControl(tester);
      await open(excluding: true);
      await expectFails(() => expectNoTapOnlyControl(tester), '"Delete"');
    });

    testWidgets('a tap declared with Semantics, inside or outside the '
        'GestureDetector', (tester) async {
      for (final control in [
        Semantics(
          label: 'Delete',
          onTap: _nothing,
          child: GestureDetector(
            onTap: _nothing,
            excludeFromSemantics: true,
            child: const Icon(Icons.delete),
          ),
        ),
        GestureDetector(
          onTap: _nothing,
          excludeFromSemantics: true,
          child: Semantics(
            label: 'Delete',
            onTap: _nothing,
            child: const Icon(Icons.delete),
          ),
        ),
      ]) {
        await pumpPage(tester, Center(child: control));
        await expectFails(() => expectNoTapOnlyControl(tester), '"Delete"');
      }
    });

    testWidgets('a control around another one that takes focus', (
      tester,
    ) async {
      await pumpPage(
        tester,
        GestureDetector(
          onTap: _nothing,
          child: Column(children: [const Text('Card'), button('Buy')]),
        ),
      );
      await expectFails(() => expectNoTapOnlyControl(tester), '"Card"');
    });

    for (final MapEntry(key: name, value: page)
        in <String, Widget Function(List<Widget>)>{
          'column': (rows) =>
              SingleChildScrollView(child: Column(children: rows)),
          'list': (rows) => ListView(children: rows),
        }.entries) {
      testWidgets('one below the fold of a $name', (tester) async {
        setViewport(tester, phonePortrait);
        await pumpPage(
          tester,
          page([
            const SizedBox(height: 2000),
            _tapOnly('Delete'),
            const SizedBox(height: 1500),
          ]),
        );
        await expectFails(() => expectNoTapOnlyControl(tester), '"Delete"');
      });
    }

    for (final MapEntry(key: name, value: open) in _modals.entries) {
      testWidgets('one inside a $name', (tester) async {
        await _openOver(tester, (context) => open(context, _tapOnly('Delete')));
        await expectFails(() => expectNoTapOnlyControl(tester), '"Delete"');
      });
    }
  });

  group('passes on', () {
    testWidgets('a disabled control and a plain text', (tester) async {
      await pumpPage(
        tester,
        const Column(
          children: [
            TextButton(onPressed: null, child: Text('Off')),
            Text('Plain'),
          ],
        ),
      );
      await expectNoTapOnlyControl(tester);
    });

    testWidgets('a GestureDetector inside a Focus', (tester) async {
      await pumpPage(tester, Focus(child: _tapOnly('Delete')));
      await expectNoTapOnlyControl(tester);
    });

    testWidgets('a button whose FocusNode was made with canRequestFocus: '
        'false, since the button turns it on', (tester) async {
      final focus = FocusNode(canRequestFocus: false);
      addTearDown(focus.dispose);
      await pumpPage(
        tester,
        TextButton(
          focusNode: focus,
          onPressed: _nothing,
          child: const Text('Delete'),
        ),
      );
      await expectTabOrder(tester, [find.text('Delete')]);
      await expectNoTapOnlyControl(tester);
    });

    testWidgets('a control that declares its own semantics inside a Focus '
        'without them', (tester) async {
      await pumpPage(
        tester,
        Center(
          child: Focus(
            includeSemantics: false,
            child: Semantics(
              container: true,
              focusable: true,
              focused: false,
              child: _tapOnly('Delete'),
            ),
          ),
        ),
      );
      await expectNoTapOnlyControl(tester);
    });

    testWidgets('a link in a text', (tester) async {
      final recognizer = TapGestureRecognizer()..onTap = _nothing;
      addTearDown(recognizer.dispose);
      await pumpPage(
        tester,
        Text.rich(
          TextSpan(
            text: 'Read the ',
            children: [TextSpan(text: 'terms', recognizer: recognizer)],
          ),
        ),
      );
      await expectNoTapOnlyControl(tester);
    });

    testWidgets('Material controls', (tester) async {
      setViewport(tester, phonePortrait);
      await pumpPage(
        tester,
        ListView(
          children: [
            const TextField(decoration: InputDecoration(labelText: 'Name')),
            const TextField(readOnly: true, onTap: _nothing),
            const SelectableText('Code'),
            dropdown('Size'),
            SwitchListTile(
              title: const Text('Alerts'),
              value: true,
              onChanged: (_) {},
            ),
            RadioGroup<int>(
              groupValue: 1,
              onChanged: (_) {},
              child: const Column(children: [Radio(value: 1), Radio(value: 2)]),
            ),
            const ListTile(
              title: Text('Language'),
              onTap: _nothing,
              trailing: IconButton(onPressed: _nothing, icon: Icon(Icons.info)),
            ),
            const ExpansionTile(title: Text('More')),
            const InputChip(
              label: Text('Tag'),
              onPressed: _nothing,
              onDeleted: _nothing,
            ),
            const DefaultTabController(
              length: 2,
              child: TabBar(
                tabs: [
                  Tab(text: 'One'),
                  Tab(text: 'Two'),
                ],
              ),
            ),
            SegmentedButton<int>(
              selected: const {1},
              onSelectionChanged: (_) {},
              segments: const [
                ButtonSegment(value: 1, label: Text('Day')),
                ButtonSegment(value: 2, label: Text('Week')),
              ],
            ),
            Slider(value: 0.5, onChanged: (_) {}),
            CalendarDatePicker(
              initialDate: DateTime(2026),
              firstDate: DateTime(2025),
              lastDate: DateTime(2027),
              onDateChanged: (_) {},
            ),
          ],
        ),
      );
      await expectNoTapOnlyControl(tester);
    });

    for (final MapEntry(key: name, value: open) in _modals.entries) {
      // The barrier is a control for a screen reader on iOS and on Android.
      testWidgets(
        'the barrier of a $name',
        (tester) async {
          await _openOver(tester, (context) => open(context, button('Yes')));
          await expectNoTapOnlyControl(tester);
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.linux,
        }),
      );
    }

    testWidgets(
      'the barrier of a drawer',
      (tester) async {
        await _openOver(tester, (context) => Scaffold.of(context).openDrawer());
        expect(find.text('Inside'), findsOneWidget);
        await expectNoTapOnlyControl(tester);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.linux,
      }),
    );
  });

  group('mayBeTapOnly', () {
    final exceptions = {
      'its label': () => find.text('Delete'),
      'the control': () => find.byType(GestureDetector).first,
      'a widget around it': () => find.byKey(const Key('around')),
    };
    for (final MapEntry(key: name, value: finder) in exceptions.entries) {
      testWidgets('leaves out a control by $name, and no other', (
        tester,
      ) async {
        await pumpPage(
          tester,
          Column(
            children: [
              Padding(
                key: const Key('around'),
                padding: const EdgeInsets.all(8),
                child: _tapOnly('Delete'),
              ),
              _tapOnly('Copy'),
            ],
          ),
        );
        final message = await failureOf(
          () => expectNoTapOnlyControl(tester, mayBeTapOnly: [finder()]),
        );
        expect(message, contains('"Copy"'));
        expect(message, isNot(contains('"Delete"')));
      });
    }

    testWidgets('leaves out a tap on the whole page, and not the controls '
        'inside it', (tester) async {
      Future<void> open(Widget control) => pumpPage(
        tester,
        GestureDetector(
          key: const Key('page'),
          onTap: _nothing,
          child: ListView(children: [const Text('Title'), control]),
        ),
      );
      Future<void> check() => expectNoTapOnlyControl(
        tester,
        mayBeTapOnly: [find.byKey(const Key('page'))],
      );
      await open(button('Save'));
      await expectFails(() => expectNoTapOnlyControl(tester), '800x600');
      await check();
      await open(_tapOnly('Delete'));
      final message = await failureOf(check);
      expect(message, contains('"Delete"'));
      expect(message, isNot(contains('800x600')));
    });
  });

  testTapOnlyControls(
    [
      formScreen,
      dialogScreen,
      sheetScreen,
      ScreenCase(
        'page with an exception below the fold',
        (tester) => pumpPage(
          tester,
          ListView(
            children: [const SizedBox(height: 2000), _tapOnly('Delete')],
          ),
        ),
        focusStops: const [],
      ),
    ],
    mayBeTapOnly: [() => find.text('Delete')],
  );
}
