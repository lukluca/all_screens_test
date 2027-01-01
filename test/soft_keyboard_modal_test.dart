import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

const _inModal = TextField(key: Key('in the modal'));
const _behind = TextField(key: Key('behind'));

/// Pages a modal opens over: none of them matters to the check of the modal.
final _pages = <String, Widget>{
  'a field': const Column(children: [_behind]),
  'a field under the keyboard': const Align(
    alignment: Alignment.bottomCenter,
    child: _behind,
  ),
  'a field in a list': ListView(
    children: const [SizedBox(height: 900), _behind, SizedBox(height: 900)],
  ),
  'a field of a type that is not listed': const Column(
    children: [CupertinoTextField()],
  ),
};

typedef _Open = void Function(BuildContext context, Widget child);

void _dialog(BuildContext context, Widget child) =>
    showDialog<void>(context: context, builder: (_) => child).ignore();

void _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => child,
).ignore();

/// Opens [modal] with [open] over a page with [page] in it, with the keyboard
/// up, and returns the area above the keyboard.
Future<Rect> _openOver(
  WidgetTester tester,
  Widget page,
  _Open open,
  Widget modal,
) async {
  setViewport(tester, phonePortrait);
  final visible = raiseSoftKeyboard(tester, 200);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(resizeToAvoidBottomInset: false, body: page)),
  );
  open(tester.element(find.byType(Scaffold)), modal);
  await tester.pumpAndSettle();
  return visible;
}

Future<void> _check(WidgetTester tester, Rect visible) async {
  await expectNoOtherTextFields(tester, {TextField}, readOnly: false);
  await expectFieldsAbove(
    tester,
    findTextFields({TextField}),
    visible,
    typedText: 'typed text',
  );
}

String _textOf(WidgetTester tester, Widget field) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(field.key!, skipOffstage: false),
        matching: find.byType(EditableText, skipOffstage: false),
        skipOffstage: false,
      ),
    )
    .controller
    .text;

void main() {
  final modals = <String, (_Open, Widget correct, Widget covered)>{
    'a dialog': (
      _dialog,
      const AlertDialog(content: _inModal),
      const Align(
        alignment: Alignment.bottomCenter,
        child: Material(child: _inModal),
      ),
    ),
    'a modal bottom sheet': (
      _sheet,
      const Padding(padding: EdgeInsets.only(bottom: 200), child: _inModal),
      _inModal,
    ),
  };

  for (final MapEntry(key: name, value: (open, correct, covered))
      in modals.entries) {
    for (final MapEntry(key: behind, value: page) in _pages.entries) {
      group('$name over $behind', () {
        testWidgets('passes when correct, and stays open', (tester) async {
          final visible = await _openOver(tester, page, open, correct);
          await _check(tester, visible);
          expect(_textOf(tester, _inModal), 'typed text');
          if (find.byKey(_behind.key!).evaluate().isNotEmpty) {
            expect(_textOf(tester, _behind), isEmpty);
          }
        });

        testWidgets('is reported when its field is under the keyboard', (
          tester,
        ) async {
          final visible = await _openOver(tester, page, open, covered);
          await expectFails(() => _check(tester, visible), 'field 0 is at');
          expect(find.byKey(_inModal.key!), findsOneWidget);
        });

        testWidgets('has no text field when only the page has', (tester) async {
          final visible = await _openOver(
            tester,
            page,
            open,
            const Text('No field'),
          );
          await expectFails(
            () => _check(tester, visible),
            'the form has no text field',
          );
        });
      });
    }
  }

  testWidgets('a field in a nested navigator is behind a dialog of the root '
      'one', (tester) async {
    final visible = await _openOver(
      tester,
      Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => const Material(child: Column(children: [_behind])),
        ),
      ),
      _dialog,
      const AlertDialog(content: _inModal),
    );
    await _check(tester, visible);
    expect(_textOf(tester, _behind), isEmpty);
    expect(_textOf(tester, _inModal), 'typed text');
  });

  testWidgets('a field under a fixed bar is not skipped', (tester) async {
    setViewport(tester, phonePortrait);
    final visible = raiseSoftKeyboard(tester, 200);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            fit: StackFit.expand,
            children: [
              Align(alignment: Alignment.bottomCenter, child: _behind),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 100,
                child: ColoredBox(color: Colors.black),
              ),
            ],
          ),
        ),
      ),
    );
    await expectFails(() => _check(tester, visible), 'field 0 is at');
  });
}
