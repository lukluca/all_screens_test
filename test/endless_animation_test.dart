import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

/// A page with a progress indicator that never stops, a text field and a
/// button, the last one below the fold.
final _loadingScreen = ScreenCase('loading', (tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const TextField(decoration: InputDecoration(labelText: 'Email')),
              const SizedBox(height: 1000),
              TextButton(onPressed: () {}, child: const Text('Send')),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}, focusStops: [() => find.text('Email'), () => find.text('Send')]);

void main() {
  group('with an animation that never ends', () {
    Future<void> open(WidgetTester tester) async {
      setViewport(tester, phonePortrait);
      await _loadingScreen.open(tester);
      expect(tester.binding.hasScheduledFrame, isTrue);
    }

    Future<Rect> openWithKeyboard(WidgetTester tester) async {
      setViewport(tester, phonePortrait);
      final visible = raiseSoftKeyboard(tester, 200);
      await _loadingScreen.open(tester);
      expect(tester.binding.hasScheduledFrame, isTrue);
      return visible;
    }

    testWidgets('the layout check passes', (tester) async {
      await open(tester);
      await expectLaidOut(tester, _loadingScreen, textFields: {TextField});
    });

    testWidgets('the focus in view check passes', (tester) async {
      await open(tester);
      await expectFocusInView(tester, stopCount: 2, keyboardHeight: 200);
    });

    testWidgets('the fields check passes, and still fails on a covered field', (
      tester,
    ) async {
      final visible = await openWithKeyboard(tester);
      Future<void> check(Rect visible) => expectFieldsAbove(
        tester,
        find.byType(TextField),
        visible,
        typedText: 'typed text',
      );
      await check(visible);
      await expectFails(() => check(Rect.zero), 'field 0 is at');
    });

    testWidgets('the submit button check passes, and still fails on a covered '
        'button', (tester) async {
      final visible = await openWithKeyboard(tester);
      final submit = find.byType(TextButton);
      await expectScrollsInto(tester, submit, visible);
      await expectFails(
        () => expectScrollsInto(tester, submit, Rect.zero),
        'the submit button is at',
      );
    });
  });
}
