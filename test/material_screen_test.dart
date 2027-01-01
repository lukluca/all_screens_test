import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

/// The widgets whose texts Material itself stops from growing.
const _limited = {AppBar, NavigationBar};

/// A Material page with an app bar, a list of controls, a field and a
/// navigation bar. The [extra] widgets are at the top of the list.
ScreenCase _materialScreen({List<Widget> extra = const []}) => ScreenCase(
  'Material page',
  (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          // Flutter mixes the items scrolled out of view with the bar below.
          body: FocusTraversalGroup(
            child: ListView(
              children: [
                ...extra,
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: 'Name',
                      helperText: 'Public',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: dropdown('Size'),
                ),
                SwitchListTile(
                  title: const Text('Alerts'),
                  value: true,
                  onChanged: (_) {},
                ),
                CheckboxListTile(
                  title: const Text('Sounds'),
                  value: false,
                  onChanged: (_) {},
                ),
                ListTile(title: const Text('Language'), onTap: () {}),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: () {},
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.person), label: 'Me'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  },
  focusStops: [
    () => find.text('Name'),
    () => dropdownButton('Size'),
    for (final label in ['Alerts', 'Sounds', 'Language', 'Save', 'Home', 'Me'])
      () => find.text(label),
  ],
);

void main() {
  final screens = [_materialScreen()];

  group('a Material page passes', () {
    testLayout(screens, textFields: {TextField});
    testLargeText(screens, textFields: {TextField});
    testTruncatedText(screens);
    testTextGrowth(screens, mayStopGrowing: _limited);
    testFocusedFieldContrast(screens, textFields: {TextField});
    testTapTargets(screens);
    testScreenReaderNames(screens);
    testFocusInView(screens);
    testKeyboardNavigation(screens);
    testTapOnlyControls(screens);
    testSoftKeyboard(
      [
        FormCase(
          screens.single,
          submit: () => find.widgetWithText(FilledButton, 'Save'),
        ),
      ],
      textFields: {TextField},
    );
  });

  group('text growth', () {
    testWidgets('fails on the texts Material limits', (tester) async {
      for (final text in ['"Settings": 22.0', '"Home": 12.0', '"Me": 12.0']) {
        await expectFails(
          () => expectTextGrows(tester, screens.single),
          '$text at 1x',
        );
      }
    });

    testWidgets('leaves out only the types it is given', (tester) async {
      await expectFails(
        () => expectTextGrows(
          tester,
          screens.single,
          mayStopGrowing: {NavigationBar},
        ),
        '"Settings": 22.0 at 1x',
      );
    });

    testWidgets('fails on a stuck text elsewhere on the page, even with the '
        'same words as one left out', (tester) async {
      for (final text in ['Stuck', 'Settings']) {
        await expectFails(
          () => expectTextGrows(
            tester,
            _materialScreen(
              extra: [Text(text, textScaler: TextScaler.noScaling)],
            ),
            mayStopGrowing: _limited,
          ),
          '"$text": 14.0 at 1x, 14.0 at 2.0x',
        );
      }
    });

    testWidgets('fails on a text left out that disappears', (tester) async {
      final screen = ScreenCase('page', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                title: Builder(
                  builder: (context) =>
                      MediaQuery.textScalerOf(context).scale(10) > 12
                      ? const SizedBox()
                      : const Text('Gone'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }, focusStops: const []);
      await expectFails(
        () => expectTextGrows(tester, screen, mayStopGrowing: _limited),
        '"Gone": missing at 2.0x',
      );
    });
  });
}
