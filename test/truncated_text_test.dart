import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

/// [child] at the top left of a page, in a box of this [height].
ScreenCase _boxed(Widget child, {required double height}) => ScreenCase(
  'text',
  (tester) => pumpPage(
    tester,
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 200, height: height, child: child),
    ),
  ),
  focusStops: const [],
);

// With Roboto, a line of this style is 20 high at 1x, 40 at 2x.
const _style = TextStyle(fontSize: 14, height: 20 / 14, fontFamily: 'Roboto');

void main() {
  setUp(() async {
    await TestWidgetsFlutterBinding.instance.runAsync(loadRoboto);
  });

  group('a text that loses only blank space passes', () {
    for (final (text, height) in [('Home', 36.0), ('Gap', 38.0)]) {
      testWidgets('"$text" in $height pixels', (tester) async {
        await expectNoNewTruncation(
          tester,
          _boxed(Text(text, style: _style), height: height),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.byType(RichText),
        );
        expect(paragraph.textSize.height, greaterThan(height + 1));
        expect(await truncatedTexts(tester), isEmpty);
      });
    }

    // On a narrower window the days of two digits wrap, and lose the second.
    testTruncatedText(
      viewports: const [phonePortrait],
      [
        ScreenCase(
          'calendar',
          (tester) => pumpPage(
            tester,
            SingleChildScrollView(
              child: CalendarDatePicker(
                initialDate: DateTime(2026, 1, 15),
                currentDate: DateTime(2026, 1, 15),
                firstDate: DateTime(2026),
                lastDate: DateTime(2026, 12, 31),
                onDateChanged: (_) {},
              ),
            ),
          ),
          focusStops: const [],
        ),
      ],
    );
  });

  group('fails on', () {
    final cut = <String, (String, double, Widget)>{
      'a text that loses a part of its letters': (
        '1',
        24,
        const Text('1', style: _style),
      ),
      'a text that loses only its descenders': (
        'Gap',
        40,
        Text('Gap', style: _style.copyWith(height: 2)),
      ),
      'a text that loses a whole line': (
        'Home\nAway',
        40,
        const Text('Home\nAway', style: _style),
      ),
      'a text that fades over its letters': (
        'Home',
        36,
        const Text('Home', style: _style, overflow: TextOverflow.fade),
      ),
      'a text that loses a part of a widget inside it': (
        'a\uFFFC',
        40,
        const Text.rich(
          TextSpan(
            text: 'a',
            children: [WidgetSpan(child: SizedBox(width: 20, height: 60))],
          ),
          style: _style,
        ),
      ),
    };
    for (final MapEntry(key: name, value: (text, height, child))
        in cut.entries) {
      testWidgets(name, (tester) async {
        final screen = _boxed(child, height: height);
        await openAtScale(tester, screen, 2);
        expect(await truncatedTexts(tester), [text]);
      });
    }

    testWidgets('letters cut at 2x only', (tester) async {
      await expectFails(
        () => expectNoNewTruncation(
          tester,
          _boxed(const Text('1', style: _style), height: 24),
        ),
        'cut at 2.0x',
      );
    });

    // They lose one pixel, half the thickness of the base of the "2".
    testWidgets('the step numbers of a Stepper', (tester) async {
      const step = Step(title: Text('Step'), content: Text('Content'));
      await openAtScale(
        tester,
        ScreenCase(
          'stepper',
          (tester) =>
              pumpPage(tester, Stepper(steps: const [step, step, step])),
          focusStops: const [],
        ),
        2,
      );
      expect(await truncatedTexts(tester), ['1', '2', '3']);
    });
  });
}
