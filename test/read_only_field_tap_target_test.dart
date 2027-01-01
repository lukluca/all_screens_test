import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';
import 'own_text_field.dart' as own;

void _open() {}

typedef _Field =
    Widget Function({VoidCallback? onTap, bool readOnly, bool enabled});

final _fields = <String, _Field>{
  'TextField': ({onTap, readOnly = true, enabled = true}) => TextField(
    onTap: onTap,
    readOnly: readOnly,
    enabled: enabled,
    decoration: null,
  ),
  'TextFormField': ({onTap, readOnly = true, enabled = true}) => TextFormField(
    onTap: onTap,
    readOnly: readOnly,
    enabled: enabled,
    decoration: null,
  ),
  'CupertinoTextField': ({onTap, readOnly = true, enabled = true}) =>
      CupertinoTextField(onTap: onTap, readOnly: readOnly, enabled: enabled),
};

Future<void> _pump(WidgetTester tester, Widget field, {double height = 30}) =>
    pumpPage(
      tester,
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 100, 16, 0),
        child: Column(
          children: [SizedBox(height: height, child: field)],
        ),
      ),
    );

void main() {
  for (final MapEntry(key: name, value: field) in _fields.entries) {
    group('a $name', () {
      for (final readOnly in [true, false]) {
        testWidgets('30 high with an onTap is reported, readOnly: $readOnly', (
          tester,
        ) async {
          await _pump(tester, field(onTap: _open, readOnly: readOnly));
          await expectFails(
            () => expectTapTargets(tester),
            'but found Size(768.0, 30.0)',
          );
        }, variant: TargetPlatformVariant.all());
      }

      testWidgets('48 high passes', (tester) async {
        await _pump(tester, field(onTap: _open), height: 48);
        await expectTapTargets(tester);
      });

      testWidgets('with no onTap is left out when read-only', (tester) async {
        await _pump(tester, field());
        await expectTapTargets(tester);
      });

      testWidgets('that is disabled is left out', (tester) async {
        await _pump(tester, field(onTap: _open, enabled: false));
        await expectTapTargets(tester);
      });

      testWidgets('that is hidden, and cannot be tapped, is left out', (
        tester,
      ) async {
        await _pump(
          tester,
          Visibility(
            visible: false,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: field(onTap: _open),
          ),
        );
        await expectTapTargets(tester);
      });
    });
  }

  testWidgets('a field of the app called TextField, with no onTap, is left '
      'out', (tester) async {
    await _pump(tester, const own.TextField());
    await expectTapTargets(tester);
  });

  testWidgets('one in a row of a list is reported', (tester) async {
    await pumpPage(
      tester,
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 100, 16, 0),
        children: [
          SizedBox(height: 30, child: _fields['TextField']!(onTap: _open)),
        ],
      ),
    );
    await expectFails(() => expectTapTargets(tester), 'tap target size');
  });

  testWidgets('a SelectableText with an onTap is left out', (tester) async {
    await _pump(tester, const SelectableText('Order 12345', onTap: _open));
    await expectTapTargets(tester);
  });
}
