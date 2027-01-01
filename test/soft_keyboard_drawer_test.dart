import 'package:all_screens_test/all_screens_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';

const _inDrawer = TextField(key: Key('in the drawer'));
const _behind = TextField(key: Key('behind'));

const _correct = Drawer(child: Column(children: [_inDrawer]));
const _covered = Drawer(
  child: Align(alignment: Alignment.bottomCenter, child: _inDrawer),
);

/// Pages a drawer opens over: none of them matters to the check of the drawer.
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

/// Shows [app] with the keyboard up, opens the drawer of its only [Scaffold],
/// and returns the area above the keyboard.
Future<Rect> _open(
  WidgetTester tester,
  Widget app, {
  TestViewport viewport = phoneLandscape,
  bool atEnd = false,
}) async {
  setViewport(tester, viewport);
  final visible = raiseSoftKeyboard(tester, 200);
  await tester.pumpWidget(MaterialApp(home: app));
  final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));
  atEnd ? scaffold.openEndDrawer() : scaffold.openDrawer();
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

Finder _typedIn(Widget field) => find.descendant(
  of: find.byKey(field.key!),
  matching: find.text('typed text'),
);

void main() {
  for (final atEnd in [false, true]) {
    Scaffold scaffold(Widget page, Widget drawer) => Scaffold(
      resizeToAvoidBottomInset: false,
      body: page,
      drawer: atEnd ? null : drawer,
      endDrawer: atEnd ? drawer : null,
    );

    for (final MapEntry(key: behind, value: page) in _pages.entries) {
      for (final viewport in softKeyboardViewports) {
        group('${atEnd ? 'an end drawer' : 'a drawer'} over $behind, '
            '${viewport.name}', () {
          testWidgets('passes when correct, and stays open', (tester) async {
            final visible = await _open(
              tester,
              scaffold(page, _correct),
              viewport: viewport,
              atEnd: atEnd,
            );
            await _check(tester, visible);
            expect(_typedIn(_inDrawer), findsOneWidget);
            expect(_typedIn(_behind), findsNothing);
          });

          testWidgets('is reported when its field is under the keyboard', (
            tester,
          ) async {
            final visible = await _open(
              tester,
              scaffold(page, _covered),
              viewport: viewport,
              atEnd: atEnd,
            );
            await expectFails(() => _check(tester, visible), 'field 0 is at');
            expect(find.byKey(_inDrawer.key!), findsOneWidget);
          });
        });
      }
    }
  }

  testWidgets('a field in the app bar is behind the drawer', (tester) async {
    final visible = await _open(
      tester,
      Scaffold(
        appBar: AppBar(title: _behind),
        drawer: _correct,
      ),
    );
    await _check(tester, visible);
    expect(_typedIn(_inDrawer), findsOneWidget);
    expect(_typedIn(_behind), findsNothing);
  });

  testWidgets('a field beside the page with the drawer is not skipped', (
    tester,
  ) async {
    final visible = await _open(
      tester,
      const Material(
        child: Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.bottomCenter, child: _behind),
            ),
            Expanded(child: Scaffold(drawer: _correct)),
          ],
        ),
      ),
    );
    await expectFails(() => _check(tester, visible), 'field 0 is at');
  });

  testWidgets('a field is checked once the drawer is closed', (tester) async {
    final visible = await _open(
      tester,
      const Scaffold(
        resizeToAvoidBottomInset: false,
        body: Align(alignment: Alignment.bottomCenter, child: _behind),
        drawer: _correct,
      ),
    );
    tester.state<ScaffoldState>(find.byType(Scaffold)).closeDrawer();
    await tester.pumpAndSettle();
    await expectFails(() => _check(tester, visible), 'field 0 is at');
  });

  testWidgets('a field under a bar that hides it from screen readers is not '
      'skipped', (tester) async {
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
                child: BlockSemantics(child: ColoredBox(color: Colors.black)),
              ),
            ],
          ),
        ),
      ),
    );
    await expectFails(() => _check(tester, visible), 'field 0 is at');
  });
}
