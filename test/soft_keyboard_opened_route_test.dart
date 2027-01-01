import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

const _name = TextField(key: Key('name'));
const _city = TextField(key: Key('city'));

typedef _OnTap = void Function(BuildContext context);

void _datePicker(BuildContext context) => showDatePicker(
  context: context,
  firstDate: DateTime(2000),
  lastDate: DateTime(2030),
  initialDate: DateTime(2020),
).ignore();

Widget _opener(_OnTap onTap) => Builder(
  builder: (context) => TextField(
    key: const Key('opener'),
    readOnly: true,
    onTap: () => onTap(context),
  ),
);

/// Opens a date picker the first time it takes focus.
class _OpensOnFocus extends StatefulWidget {
  const _OpensOnFocus();

  @override
  State<_OpensOnFocus> createState() => _OpensOnFocusState();
}

class _OpensOnFocusState extends State<_OpensOnFocus> {
  final _focus = FocusNode();
  var _opened = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus && !_opened) {
        _opened = true;
        _datePicker(context);
      }
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(focusNode: _focus);
}

Future<Rect> _open(WidgetTester tester, Widget page) async {
  setViewport(tester, phonePortrait);
  final visible = raiseSoftKeyboard(tester, 200);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        drawer: const Drawer(child: Text('Drawer')),
        body: page,
      ),
    ),
  );
  return visible;
}

/// A form with [opener] in the middle, and the last field under the keyboard
/// when it is [covered].
Widget _form(Widget opener, {required bool covered}) =>
    Column(children: [_name, opener, if (covered) const Spacer(), _city]);

Future<void> _check(WidgetTester tester, Rect visible) => expectFieldsAbove(
  tester,
  findTextFields({TextField}),
  visible,
  typedText: 'typed text',
);

Finder _typedIn(Widget field) => find.descendant(
  of: find.byKey(field.key!),
  matching: find.text('typed text'),
);

void main() {
  final openers = <String, Widget>{
    'a date picker': _opener(_datePicker),
    'a date picker when it takes focus': const _OpensOnFocus(),
    'a date picker after a while': _opener(
      (context) => Future<void>.delayed(
        const Duration(milliseconds: 250),
        () => context.mounted ? _datePicker(context) : null,
      ).ignore(),
    ),
    'two dialogs': _opener((context) {
      _datePicker(context);
      _datePicker(context);
    }),
    'a modal that the back button does not close': _opener(
      (context) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => const PopScope(canPop: false, child: Text('Sheet')),
      ).ignore(),
    ),
    'a page': _opener(
      (context) => Navigator.of(context)
          .push<void>(
            MaterialPageRoute(builder: (_) => const Scaffold(body: _city)),
          )
          .ignore(),
    ),
    'a drawer': _opener((context) => Scaffold.of(context).openDrawer()),
    'a search view': SearchAnchor.bar(suggestionsBuilder: (_, _) => const []),
  };

  for (final MapEntry(key: name, value: opener) in openers.entries) {
    group('after a field that opens $name', () {
      testWidgets('a field under the keyboard is reported', (tester) async {
        final visible = await _open(tester, _form(opener, covered: true));
        await expectFails(() => _check(tester, visible), 'field 2 is at');
      });

      testWidgets('a correct field is typed into', (tester) async {
        final visible = await _open(tester, _form(opener, covered: false));
        await _check(tester, visible);
        expect(_typedIn(_name), findsOneWidget);
        expect(_typedIn(_city), findsOneWidget);
      });
    });
  }

  testWidgets('a field in a dialog opens another one: only that is closed', (
    tester,
  ) async {
    final visible = await _open(tester, const Column(children: [_name]));
    showDialog<void>(
      context: tester.element(find.byKey(_name.key!)),
      builder: (_) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [_opener(_datePicker), _city],
        ),
      ),
    ).ignore();
    await tester.pumpAndSettle();

    await _check(tester, visible);
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(_typedIn(_city), findsOneWidget);
    expect(_typedIn(_name), findsNothing);
  });

  // As in an app with a shell route: the date picker opens on the root one.
  final holders = <String, void Function(BuildContext, Widget)>{
    'a drawer': (context, _) => Scaffold.of(context).openDrawer(),
    'a persistent bottom sheet': (context, form) =>
        Scaffold.of(context).showBottomSheet((_) => form),
  };

  for (final MapEntry(key: name, value: show) in holders.entries) {
    group('in $name of a nested navigator, after a date picker', () {
      Future<Rect> open(WidgetTester tester, {required bool covered}) async {
        setViewport(tester, phonePortrait);
        final visible = raiseSoftKeyboard(tester, 200);
        final form = _form(_opener(_datePicker), covered: covered);
        await tester.pumpWidget(
          MaterialApp(
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  resizeToAvoidBottomInset: false,
                  drawer: Drawer(child: form),
                  body: const Text('Page'),
                ),
              ),
            ),
          ),
        );
        show(tester.element(find.text('Page')), form);
        await tester.pumpAndSettle();
        return visible;
      }

      testWidgets('a field under the keyboard is reported', (tester) async {
        final visible = await open(tester, covered: true);
        await expectFails(() => _check(tester, visible), 'field 2 is at');
      });

      testWidgets('a correct field is typed into', (tester) async {
        final visible = await open(tester, covered: false);
        await _check(tester, visible);
        expect(find.byType(DatePickerDialog), findsNothing);
        expect(_typedIn(_name), findsOneWidget);
        expect(_typedIn(_city), findsOneWidget);
      });
    });
  }

  testWidgets('a modal that cannot be closed is reported', (tester) async {
    var isBlocked = false;
    final visible = await _open(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Stack(
          children: [
            _form(
              _opener((_) => setState(() => isBlocked = true)),
              covered: false,
            ),
            if (isBlocked) const ModalBarrier(),
          ],
        ),
      ),
    );
    await expectFails(
      () => _check(tester, visible),
      'typing into field 1 opened a modal that cannot be closed',
    );
  });
}
