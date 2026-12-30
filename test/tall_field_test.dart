import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

const _helped = TextField(
  decoration: InputDecoration(labelText: 'Name', helperText: 'Others see it'),
);

/// Opens [body] under an app bar on the smallest phone on its side, with the
/// keyboard up: 64 pixels are left between the two.
Future<Rect> _open(
  WidgetTester tester,
  Widget body, {
  bool makesRoom = true,
}) async {
  setViewport(tester, smallestPhoneLandscape);
  final visible = raiseSoftKeyboard(tester, 200);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Form')),
        resizeToAvoidBottomInset: makesRoom,
        body: body,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return visible;
}

Future<void> _check(WidgetTester tester, Rect visible) => expectFieldsAbove(
  tester,
  find.byType(TextField),
  visible,
  typedText: 'typed text',
);

void main() {
  group('a field taller than the room above the keyboard', () {
    for (final (name, field) in [
      ('with a helper text', _helped),
      ('with many lines', const TextField(minLines: 6, maxLines: 6)),
    ]) {
      testWidgets('$name passes when the cursor is visible', (tester) async {
        final visible = await _open(tester, ListView(children: [field]));
        await _check(tester, visible);
        expect(
          tester.getRect(find.byType(TextField)).height,
          greaterThan(64),
          reason: 'the field would fit',
        );
      });

      testWidgets('$name fails when the cursor is under the keyboard', (
        tester,
      ) async {
        final visible = await _open(
          tester,
          ListView(children: [_MovesDown(by: 60, child: field)]),
          // Else the list scrolls to the cursor.
          makesRoom: false,
        );
        await expectFails(
          () => _check(tester, visible),
          'the cursor of field 0, which is taller than the room left, is at',
        );
      });
    }

    testWidgets('fails when the cursor is behind the app bar', (tester) async {
      final visible = await _open(
        tester,
        ListView(children: const [_MovesDown(by: -40, child: _helped)]),
      );
      await expectFails(() => _check(tester, visible), 'the cursor of field 0');
    });

    testWidgets('is measured on a page that makes no room too', (tester) async {
      final visible = await _open(
        tester,
        ListView(children: const [_helped, SizedBox(height: 400)]),
        makesRoom: false,
      );
      await _check(tester, visible);
    });
  });

  testWidgets('a field that would fit must still be whole', (tester) async {
    // The cursor stays above the keyboard, the bottom of the field does not.
    final visible = await _open(
      tester,
      ListView(children: const [_MovesDown(by: 24, child: TextField())]),
    );
    await expectFails(() => _check(tester, visible), 'field 0 is at');
  });
}

/// Draws [child] lower by [by] once it has focus.
class _MovesDown extends StatefulWidget {
  const _MovesDown({required this.by, required this.child});

  final double by;
  final Widget child;

  @override
  State<_MovesDown> createState() => _MovesDownState();
}

class _MovesDownState extends State<_MovesDown> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: Transform.translate(
      offset: Offset(0, _focused ? widget.by : 0),
      child: widget.child,
    ),
  );
}
