import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

const _helped = TextField(
  decoration: InputDecoration(labelText: 'Email', helperText: 'Work email'),
);
const _multiline = TextField(maxLines: 8);

/// A page under an [AppBar]: on [smallestPhoneLandscape], with the keyboard up,
/// 64 pixels are left when it [resizes].
Widget _page(List<Widget> children, {bool resizes = true}) => MaterialApp(
  home: Scaffold(
    resizeToAvoidBottomInset: resizes,
    appBar: AppBar(title: const Text('Title')),
    body: SingleChildScrollView(child: Column(children: children)),
  ),
);

Future<void> Function() _check(
  WidgetTester tester,
  Rect visible, {
  String typedText = 'typed text',
}) =>
    () => expectFieldsAbove(
      tester,
      find.byType(TextField),
      visible,
      typedText: typedText,
    );

Rect _keyboardUp(WidgetTester tester) {
  setViewport(tester, smallestPhoneLandscape);
  return raiseSoftKeyboard(tester, 200);
}

void main() {
  for (final (name, field) in [
    ('with a helper text', _helped),
    ('of several lines', _multiline),
  ]) {
    group('a field $name, taller than the room left', () {
      testSoftKeyboard(
        [
          FormCase(
            ScreenCase(
              name,
              (tester) => tester.pumpWidget(
                _page([
                  const SizedBox(height: 300),
                  field,
                  TextButton(onPressed: () {}, child: const Text('Send')),
                ]),
              ),
              focusStops: const [],
            ),
            submit: () => find.widgetWithText(TextButton, 'Send'),
          ),
        ],
        textFields: {TextField},
      );

      testWidgets('is not whole above the keyboard', (tester) async {
        _keyboardUp(tester);
        await tester.pumpWidget(_page([field]));
        expect(
          tester.getSize(find.byType(TextField)).height,
          greaterThan(tester.getSize(find.byType(Scrollable).first).height),
        );
      });
    });
  }

  testWidgets('the last of many lines typed is the one expected', (
    tester,
  ) async {
    final visible = _keyboardUp(tester);
    await tester.pumpWidget(_page([_multiline]));
    await _check(tester, visible, typedText: 'line\n' * 20)();
  });

  testWidgets('a line under the keyboard is reported', (tester) async {
    final visible = _keyboardUp(tester);
    // Taller than all the window above the keyboard, and typed at its end.
    await tester.pumpWidget(
      _page([const SizedBox(height: 40), _multiline], resizes: false),
    );
    await expectFails(
      _check(tester, visible, typedText: 'line\n' * 7),
      'the line being typed into in field 0 is at',
    );
  });

  testWidgets('the line of a field with a helper text, under the keyboard, is '
      'reported', (tester) async {
    final visible = _keyboardUp(tester);
    // The area is shorter than the field, and below the top of the keyboard.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 64,
              child: SingleChildScrollView(child: _helped),
            ),
          ),
        ),
      ),
    );
    await expectFails(
      _check(tester, visible),
      'the line being typed into in field 0 is at',
    );
  });

  testWidgets('a field taller than the room left is accepted on a page that '
      'does not resize', (tester) async {
    final visible = _keyboardUp(tester);
    // It would fit in the window above the keyboard, but not under the app bar.
    await tester.pumpWidget(_page([_helped], resizes: false));
    await _check(tester, visible)();
  });

  testWidgets('a field that would fit is expected to be whole', (tester) async {
    final visible = _keyboardUp(tester);
    // Shorter than the 64 pixels left. Its line is above the keyboard, its
    // bottom is not.
    await tester.pumpWidget(
      _page(const [SizedBox(height: 24), TextField()], resizes: false),
    );
    expect(tester.getSize(find.byType(TextField)).height, lessThan(64));
    await expectLater(
      _check(tester, visible),
      throwsA(
        isA<TestFailure>().having(
          (e) => e.message,
          'message',
          allOf(contains('field 0 is at'), isNot(contains('the line'))),
        ),
      ),
    );
  });

  for (final (what, control, check) in [
    (
      'the submit button',
      find.byType(TextButton),
      (WidgetTester tester, Rect visible) =>
          expectScrollsInto(tester, find.byType(TextButton), visible),
    ),
    (
      'field 0',
      find.byType(TextField),
      (WidgetTester tester, Rect visible) => _check(tester, visible)(),
    ),
  ]) {
    testWidgets('$what may be out by a rounding error, not by half a pixel', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page([
          const SizedBox(height: 50),
          const TextField(),
          TextButton(onPressed: () {}, child: const Text('Send')),
        ]),
      );
      final rect = tester.getRect(control);
      // With room to spare on the other side: of a field taller than the area,
      // only the line would be checked.
      Rect cutAbove(double by) =>
          Rect.fromLTRB(0, rect.top + by, 800, rect.bottom + 100);
      Rect cutBelow(double by) =>
          Rect.fromLTRB(0, rect.top - 50, 800, rect.bottom - by);

      const roundingError = 1e-12;
      expect(cutAbove(roundingError).top, greaterThan(rect.top));
      expect(cutBelow(roundingError).bottom, lessThan(rect.bottom));
      for (final cut in [cutAbove, cutBelow]) {
        await check(tester, cut(roundingError));
        await expectFails(() => check(tester, cut(0.5)), '$what is at');
      }
    });
  }
}
