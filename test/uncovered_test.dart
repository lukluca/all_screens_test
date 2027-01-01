import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

/// A field called "Code", with a label and a value that are easy to read or
/// not.
Widget _field({required bool readable, int lines = 1, String? value}) {
  final style = TextStyle(
    color: readable ? Colors.black : const Color(0xFFDDDDDD),
  );
  return TextFormField(
    initialValue: value,
    readOnly: true,
    minLines: lines,
    maxLines: lines,
    style: style,
    decoration: InputDecoration(
      labelText: 'Code',
      labelStyle: value == null ? style : null,
      floatingLabelStyle: value == null
          ? style
          : const TextStyle(color: Colors.black),
    ),
  );
}

/// A field whose taps go to what is around it, as one that opens a picker.
Widget _absorbed(Widget field) => GestureDetector(
  onTap: () {},
  child: AbsorbPointer(child: field),
);

/// [child] in a page that scrolls under a bar.
Widget _underBar(Widget child) => Stack(
  children: [
    SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 300),
          child,
          const SizedBox(height: 2000),
        ],
      ),
    ),
    const Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 100,
      child: ColoredBox(color: Colors.white),
    ),
  ],
);

Widget _centered(Widget child) => Center(child: child);

void main() {
  Future<void> open(WidgetTester tester, Widget page) {
    setViewport(tester, phonePortrait);
    return pumpPage(tester, page);
  }

  group('contrast of a field', () {
    final pages = <String, Widget Function({required bool readable})>{
      'in an AbsorbPointer': ({required readable}) =>
          _centered(_absorbed(_field(readable: readable))),
      'in an IgnorePointer': ({required readable}) =>
          _centered(IgnorePointer(child: _field(readable: readable))),
      'taller than the window': ({required readable}) =>
          SingleChildScrollView(child: _field(readable: readable, lines: 90)),
      'under a bar over the page': ({required readable}) =>
          _underBar(_field(readable: readable)),
      'in an AbsorbPointer, with a value': ({required readable}) =>
          _centered(_absorbed(_field(readable: readable, value: 'Hello'))),
      'taller than the window, with a value': ({required readable}) =>
          SingleChildScrollView(
            child: _field(readable: readable, lines: 90, value: 'Hello'),
          ),
      'under a bar over the page, with a value': ({required readable}) =>
          _underBar(_field(readable: readable, value: 'Hello')),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      testWidgets('is read $name', (tester) async {
        await open(tester, page(readable: false));
        await expectFails(
          () => expectFocusedFieldContrast(tester, find.byType(TextField)),
          'the contrast of "${name.endsWith('value') ? 'Hello' : 'Code'}"',
        );
        await open(tester, const SizedBox());
        await open(tester, page(readable: true));
        await expectFocusedFieldContrast(tester, find.byType(TextField));
      });
    }
  });

  group('a control receives a tap', () {
    Future<void> check(WidgetTester tester, String label) => expectReceivesTap(
      tester,
      find.text(label),
      textFields: const {TextField},
    );

    testWidgets('when what is around the field takes it', (tester) async {
      await open(tester, _centered(_absorbed(_field(readable: true))));
      await check(tester, 'Code');
    });

    testWidgets('when it is taller than the window', (tester) async {
      await open(
        tester,
        SingleChildScrollView(child: _field(readable: true, lines: 90)),
      );
      await check(tester, 'Code');
    });

    testWidgets('when it scrolls out of a bar over the page', (tester) async {
      await open(tester, _underBar(button('Go')));
      await check(tester, 'Go');
    });

    testWidgets('but not when nothing around the field does', (tester) async {
      for (final page in [
        _centered(AbsorbPointer(child: _field(readable: true))),
        // The page takes the tap, for something else.
        GestureDetector(
          onTap: () {},
          child: _centered(AbsorbPointer(child: _field(readable: true))),
        ),
        SingleChildScrollView(
          child: AbsorbPointer(child: _field(readable: true)),
        ),
      ]) {
        await open(tester, page);
        await expectFails(
          () => check(tester, 'Code'),
          'a control does not receive a tap, even after scrolling: '
          'widget with text "Code"',
        );
      }
    });

    testWidgets('but not when something is always over it', (tester) async {
      await open(
        tester,
        Stack(
          children: [
            _absorbed(_field(readable: true)),
            const Positioned.fill(child: ColoredBox(color: Colors.white)),
          ],
        ),
      );
      await expectFails(
        () => check(tester, 'Code'),
        'a control does not receive a tap',
      );
    });
  });

  group('on a page where Tab reaches no control', () {
    Future<void> openTapOnly(WidgetTester tester) => open(
      tester,
      GestureDetector(onTap: () {}, child: const Text('Tap me')),
    );

    testWidgets('the focus in view check fails', (tester) async {
      await openTapOnly(tester);
      await expectFails(
        () => expectFocusInView(tester, stopCount: 1),
        'Tab 0 reached no control',
      );
    });

    testWidgets('the check with showsFocus fails', (tester) async {
      await openTapOnly(tester);
      await expectFails(
        () => expectFocusShown(tester, stopCount: 1, showsFocus: (_) => true),
        'Tab 0 reached no control',
      );
    });
  });

  group('under the on-screen keyboard', () {
    Future<void> check(WidgetTester tester, Widget last) async {
      setViewport(tester, phonePortrait);
      final visible = raiseSoftKeyboard(tester, 200);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Column(children: [const TextField(), const Spacer(), last]),
          ),
        ),
      );
      await expectFieldsAbove(
        tester,
        find.byType(TextField),
        visible,
        typedText: 'typed text',
      );
    }

    testWidgets('a field that cannot be typed into is accepted', (
      tester,
    ) async {
      await check(tester, const TextField(readOnly: true));
      await check(tester, const TextField(enabled: false));
    });

    testWidgets('a field that can is not', (tester) async {
      await expectFails(
        () => check(tester, const TextField()),
        'field 1 is at',
      );
    });
  });

  testWidgets('a width over the limit by a rounding error is accepted', (
    tester,
  ) async {
    setViewport(tester, desktopWindow);
    Future<void> check(double width) async {
      await pumpPage(
        tester,
        Center(
          child: SizedBox(width: width, child: const Placeholder()),
        ),
      );
      await expectMaxWidth(tester, find.byType(Placeholder), 600);
    }

    await check(600.0000001);
    await expectFails(() => check(600.1), '600.1 wide');
  });
}
