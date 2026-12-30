import 'package:all_screens_test/src/form_case.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers two tests per form and window, with an on-screen keyboard
/// [keyboardHeight] logical pixels high: the field being typed into and the
/// submit control stay above it.
///
/// The keyboard is a bottom view inset: only the space it takes is simulated.
/// [textField] is the app's text field widget, such as `TextField`, and
/// [typedText] what is typed into each one.
void testSoftKeyboard(
  List<FormCase> forms, {
  required Type textField,
  String typedText = 'typed text',
  double keyboardHeight = 200,
  List<TestViewport> viewports = softKeyboardViewports,
}) {
  for (final form in forms) {
    for (final viewport in viewports) {
      group('${form.screen.name}, keyboard up, ${viewport.name}', () {
        Future<Rect> open(WidgetTester tester) async {
          setViewport(tester, viewport);
          final visible = raiseSoftKeyboard(tester, keyboardHeight);
          await form.screen.open(tester);
          return visible;
        }

        testWidgets('the field being typed into stays above the keyboard', (
          tester,
        ) async {
          final visible = await open(tester);
          await expectFieldsAbove(
            tester,
            find.byType(textField),
            visible,
            typedText: typedText,
          );
        });

        testWidgets('the submit button can be scrolled above the keyboard', (
          tester,
        ) async {
          final visible = await open(tester);
          await expectScrollsInto(tester, form.submit(), visible);
        });
      });
    }
  }
}

/// Covers the bottom [height] logical pixels of the window with a keyboard for
/// the current test, and returns the area above it.
Rect raiseSoftKeyboard(WidgetTester tester, double height) {
  final pixelRatio = tester.view.devicePixelRatio;
  tester.view.viewInsets = FakeViewPadding(bottom: height * pixelRatio);
  addTearDown(tester.view.resetViewInsets);
  final window = tester.view.physicalSize / pixelRatio;
  return Offset.zero & Size(window.width, window.height - height);
}

/// Types [typedText] into each of [fields], and expects the field to stay
/// inside [visible] while it is typed into.
Future<void> expectFieldsAbove(
  WidgetTester tester,
  Finder fields,
  Rect visible, {
  required String typedText,
}) async {
  expect(fields, findsWidgets, reason: 'the form has no text field');
  for (var i = 0; i < fields.evaluate().length; i++) {
    final field = fields.at(i);
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.enterText(field, typedText);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    _expectInside(tester.getRect(field), visible, 'field $i');
  }
}

/// Expects [control] to fit inside [visible] once it is scrolled into view.
Future<void> expectScrollsInto(
  WidgetTester tester,
  Finder control,
  Rect visible,
) async {
  expect(control, findsOneWidget);
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  _expectInside(tester.getRect(control), visible, 'the submit button');
}

void _expectInside(Rect rect, Rect visible, String what) => expect(
  rect.top >= visible.top && rect.bottom <= visible.bottom,
  isTrue,
  reason: '$what is at $rect, not inside the area above the keyboard $visible',
);
