import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

const _both = {TextField, CupertinoTextField};

const _material = TextField(decoration: InputDecoration(labelText: 'Email'));

Widget _cupertino({Color color = Colors.black}) => CupertinoTextField(
  placeholder: 'Code',
  placeholderStyle: TextStyle(color: color),
);

ScreenCase _screen(List<Widget> children) => ScreenCase(
  'two types',
  (tester) => pumpPage(
    tester,
    SingleChildScrollView(child: Column(children: children)),
  ),
  focusStops: [() => find.text('Email'), () => find.text('Code')],
);

void main() {
  group('a screen with two types of field', () {
    final screens = [
      _screen([_material, _cupertino(), button('Send')]),
    ];
    testLayout(screens, textFields: _both);
    testLargeText(screens, textFields: _both);
    testFocusedFieldContrast(screens, textFields: _both);
    testSoftKeyboard([
      FormCase(
        screens.single,
        submit: () => find.widgetWithText(TextButton, 'Send'),
      ),
    ], textFields: _both);

    testWidgets('has the contrast of the second one checked', (tester) async {
      await pumpPage(
        tester,
        Column(
          children: [
            _material,
            _cupertino(color: const Color(0xFFEEEEEE)),
          ],
        ),
      );
      await expectFocusedFieldContrast(tester, findTextFields({TextField}));
      await expectFails(
        () => expectFocusedFieldContrast(tester, findTextFields(_both)),
        'the contrast of "Code"',
      );
    });

    testWidgets('has the second one checked above the keyboard', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      final visible = raiseSoftKeyboard(tester, 200);
      // The page does not make room for the keyboard.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Column(children: [_material, const Spacer(), _cupertino()]),
          ),
        ),
      );
      Future<void> check(Set<Type> types) => expectFieldsAbove(
        tester,
        findTextFields(types),
        visible,
        typedText: 'a',
      );
      await check({TextField});
      await expectFails(() => check(_both), 'above the keyboard');
    });
  });

  group('a field of a type that is not given', () {
    testWidgets('is reported with the types around it', (tester) async {
      await pumpPage(tester, Column(children: [_material, _cupertino()]));
      await expectFails(
        () => expectNoOtherTextFields(tester, {TextField}),
        'CupertinoTextField',
      );
      await expectNoOtherTextFields(tester, _both);
    });

    testWidgets('is reported below the fold of a lazy list', (tester) async {
      await pumpPage(
        tester,
        ListView(
          children: [_material, const SizedBox(height: 3000), _cupertino()],
        ),
      );
      await expectFails(
        () => expectNoOtherTextFields(tester, {TextField}),
        'CupertinoTextField',
      );
    });

    testWidgets('can be left out when it is read-only', (tester) async {
      await pumpPage(tester, const SelectableText('Hello'));
      await expectFails(
        () => expectNoOtherTextFields(tester, {TextField}),
        'SelectableText',
      );
      await expectNoOtherTextFields(tester, {TextField}, readOnly: false);
    });
  });

  group('a field of a type that is not given, not drawn,', () {
    Future<void> check(WidgetTester tester, Widget field) async {
      await pumpPage(tester, Column(children: [_material, field]));
      await expectNoOtherTextFields(tester, {TextField});
    }

    testWidgets('is left out in a Visibility', (tester) async {
      await check(
        tester,
        Visibility.maintain(visible: false, child: _cupertino()),
      );
    });

    testWidgets('is left out when it does not take taps', (tester) async {
      await check(
        tester,
        IgnorePointer(child: Opacity(opacity: 0, child: _cupertino())),
      );
    });

    testWidgets('is reported when it takes taps', (tester) async {
      await expectFails(
        () => check(tester, Opacity(opacity: 0, child: _cupertino())),
        'CupertinoTextField',
      );
    });
  });

  testWidgets('a field inside another given type is found once', (
    tester,
  ) async {
    await pumpPage(tester, Form(child: TextFormField()));
    expect(findTextFields({TextFormField, TextField}), findsOneWidget);
  });

  for (final type in [SelectableText, EditableText]) {
    testWidgets('the contrast of a $type is checked', (tester) async {
      await pumpPage(
        tester,
        const SelectableText(
          'Hello',
          style: TextStyle(color: Color(0xFFEEEEEE)),
        ),
      );
      await expectFails(
        () => expectFocusedFieldContrast(tester, findTextFields({type})),
        'the contrast of "Hello"',
      );
    });
  }
}
