import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

/// Shows [field], or only keeps its room.
typedef _Hide = Widget Function(Widget field, {required bool shown});

final _ways = <String, _Hide>{
  'Visibility': (field, {required shown}) =>
      Visibility.maintain(visible: shown, child: field),
  'Opacity': (field, {required shown}) => IgnorePointer(
    ignoring: !shown,
    child: Opacity(opacity: shown ? 1 : 0, child: field),
  ),
  'AbsorbPointer': (field, {required shown}) => Opacity(
    opacity: shown ? 1 : 0,
    child: AbsorbPointer(absorbing: !shown, child: field),
  ),
};

/// A box per digit of a one-time code, with a transparent field over them.
Widget _codeField([TextEditingController? controller]) => Stack(
  children: [
    Row(
      children: [
        for (var i = 0; i < 6; i++)
          const SizedBox(width: 40, height: 48, child: Placeholder()),
      ],
    ),
    Positioned.fill(
      child: Opacity(opacity: 0, child: TextField(controller: controller)),
    ),
  ],
);

/// A field of the app that hides itself.
class _AppField extends StatelessWidget {
  const _AppField({required this.shown});

  final bool shown;

  @override
  Widget build(BuildContext context) =>
      Visibility.maintain(visible: shown, child: const TextField());
}

/// A page that does not make room for the keyboard, with [top] above it and
/// [bottom] under it.
Future<void> _expectAbove(
  WidgetTester tester, {
  required Widget top,
  required Widget bottom,
  Type type = TextField,
}) async {
  setViewport(tester, phonePortrait);
  final visible = raiseSoftKeyboard(tester, 200);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Column(children: [top, const Spacer(), bottom]),
      ),
    ),
  );
  await expectFieldsAbove(
    tester,
    find.byType(type),
    visible,
    typedText: 'typed text',
  );
}

void main() {
  for (final MapEntry(key: name, value: hide) in _ways.entries) {
    group('a field under the keyboard, in $name,', () {
      testWidgets('is skipped while hidden', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await _expectAbove(
          tester,
          top: const TextField(),
          bottom: hide(TextField(controller: controller), shown: false),
        );
        expect(controller.text, isEmpty);
      });

      testWidgets('is reported once shown', (tester) async {
        await expectFails(
          () => _expectAbove(
            tester,
            top: const TextField(),
            bottom: hide(const TextField(), shown: true),
          ),
          'field 1 is at',
        );
      });

      testWidgets('does not count as a field of the form while hidden', (
        tester,
      ) async {
        await expectFails(
          () => _expectAbove(
            tester,
            top: const SizedBox(),
            bottom: hide(const TextField(), shown: false),
          ),
          'the form has no text field',
        );
      });
    });
  }

  testWidgets('a transparent field that takes taps is typed into', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _expectAbove(
      tester,
      top: _codeField(controller),
      bottom: const SizedBox(),
    );
    expect(controller.text, 'typed text');
  });

  testWidgets('a transparent field that takes taps is reported under the '
      'keyboard', (tester) async {
    await expectFails(
      () => _expectAbove(tester, top: const TextField(), bottom: _codeField()),
      'field 1 is at',
    );
  });

  testWidgets('a field that hides itself is skipped', (tester) async {
    await _expectAbove(
      tester,
      type: _AppField,
      top: const _AppField(shown: true),
      bottom: const _AppField(shown: false),
    );
  });
}
