import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoDatePicker, CupertinoPicker, CupertinoSlider;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

final _slider = Slider(value: 0.5, onChanged: (_) {});

final _controls = <String, Widget>{
  'Slider': _slider,
  'RangeSlider': RangeSlider(
    values: const RangeValues(0.2, 0.8),
    onChanged: (_) {},
  ),
  'CupertinoSlider': CupertinoSlider(value: 0.5, onChanged: (_) {}),
  'CupertinoPicker': SizedBox(
    height: 200,
    child: CupertinoPicker(
      itemExtent: 40,
      onSelectedItemChanged: (_) {},
      children: const [Text('Small'), Text('Large')],
    ),
  ),
  'CupertinoDatePicker': SizedBox(
    height: 200,
    child: CupertinoDatePicker(
      initialDateTime: DateTime(2026, 5, 4, 9, 30),
      onDateTimeChanged: (_) {},
    ),
  ),
};

Future<void> _expectNoName(WidgetTester tester) => expectFails(
  () => expectScreenReaderNames(tester),
  'controls to adjust, such as a slider, with no name',
);

void main() {
  for (final MapEntry(key: type, value: control) in _controls.entries) {
    group('a $type', () {
      testWidgets('with no name is reported', (tester) async {
        await pumpPage(tester, Center(child: control));
        await _expectNoName(tester);
      });

      testWidgets('named by Semantics passes', (tester) async {
        await pumpPage(
          tester,
          Center(
            child: Semantics(label: 'Name', child: control),
          ),
        );
        await expectScreenReaderNames(tester);
      });
    });
  }

  testWidgets('a slider merged with its text passes', (tester) async {
    await pumpPage(
      tester,
      MergeSemantics(
        child: Row(
          children: [
            const Text('Volume'),
            Expanded(child: _slider),
          ],
        ),
      ),
    );
    await expectScreenReaderNames(tester);
  });

  testWidgets('a slider next to a text is reported', (tester) async {
    await pumpPage(tester, Column(children: [const Text('Volume'), _slider]));
    await _expectNoName(tester);
  });

  testWidgets('a slider in a named group with other controls is reported', (
    tester,
  ) async {
    await pumpPage(
      tester,
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Settings',
        child: Column(children: [_slider, button('Save')]),
      ),
    );
    await _expectNoName(tester);
  });

  testWidgets('the name of a dialog is not the name of its slider', (
    tester,
  ) async {
    await pumpPage(
      tester,
      AlertDialog(semanticLabel: 'Settings', content: _slider),
    );
    await _expectNoName(tester);
  });

  testWidgets('a slider with no name below the fold is reported', (
    tester,
  ) async {
    await pumpPage(
      tester,
      ListView(children: [const SizedBox(height: 3000), _slider]),
    );
    await _expectNoName(tester);
  });

  for (final use24Hours in [false, true]) {
    testWidgets('the time picker of Material passes, '
        '${use24Hours ? 24 : 12} hours', (tester) async {
      await pumpPage(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(alwaysUse24HourFormat: use24Hours),
            child: const TimePickerDialog(
              initialTime: TimeOfDay(hour: 9, minute: 5),
            ),
          ),
        ),
      );
      await expectScreenReaderNames(tester);
    });
  }
}
