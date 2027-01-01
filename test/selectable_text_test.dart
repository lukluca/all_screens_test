import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

const _text = SelectableText('Order 12345');

final _smallButton = GestureDetector(
  onTap: () {},
  child: const SizedBox(width: 20, height: 20, child: Text('x')),
);

final _unnamedButton = GestureDetector(
  onTap: () {},
  child: const SizedBox(width: 60, height: 60),
);

Widget _away(Widget child) =>
    Padding(padding: const EdgeInsets.fromLTRB(16, 100, 16, 0), child: child);

/// The places a text can be in, which change the semantics node it has.
final _places = <String, Widget Function(List<Widget> children)>{
  'a column': (children) => _away(Column(children: children)),
  'a row of a list': (children) =>
      _away(ListView(children: [Row(children: children)])),
};

void main() {
  for (final MapEntry(key: place, value: build) in _places.entries) {
    group('in $place,', () {
      for (final (name, text) in const [
        ('a selectable text', _text),
        ('a rich one', SelectableText.rich(TextSpan(text: 'Order 12345'))),
        ('one with a label', SelectableText('12345', semanticsLabel: 'Order')),
      ]) {
        testWidgets('$name needs no name and no size', (tester) async {
          await pumpPage(tester, build([text]));
          await expectScreenReaderNames(tester);
          await expectTapTargets(tester);
        }, variant: TargetPlatformVariant.all());
      }

      testWidgets('a small control next to it is reported', (tester) async {
        await pumpPage(tester, build([_text, _smallButton]));
        await expectFails(() => expectTapTargets(tester), 'tap target size');
      });

      testWidgets('a control with no name next to it is reported', (
        tester,
      ) async {
        await pumpPage(tester, build([_text, _unnamedButton]));
        // In a list it shares its node with the text: the message differs.
        await failureOf(() => expectScreenReaderNames(tester));
      });
    });
  }

  for (final value in ['', 'Order 12345']) {
    testWidgets('a read-only field with the value "$value" needs a name', (
      tester,
    ) async {
      final controller = TextEditingController(text: value);
      addTearDown(controller.dispose);
      await pumpPage(
        tester,
        _away(TextField(controller: controller, readOnly: true)),
      );
      await expectFails(
        () => expectScreenReaderNames(tester),
        'text fields with no name',
      );
    });
  }
}
