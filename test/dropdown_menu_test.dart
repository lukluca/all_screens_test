import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'expect_fails.dart';
import 'fixtures.dart';

final Finder _field = find.widgetWithText(TextField, 'Size');
final Finder _button = dropdownButton('Size');

/// On a desktop the field of the menu takes focus too. Flutter orders the
/// button by its copy that is not drawn, at the start of the menu, so it comes
/// first.
List<Finder> _menuStops() => switch (defaultTargetPlatform) {
  TargetPlatform.macOS => [_button, _field],
  _ => [_button],
};

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.macOS,
  });

  for (final (name, page, before, after) in [
    ('alone', Center(child: dropdown('Size')), <String>[], <String>[]),
    (
      'between two controls',
      Column(children: [button('One'), dropdown('Size'), button('Two')]),
      ['One'],
      ['Two'],
    ),
    (
      'below the fold',
      SingleChildScrollView(
        child: Column(
          children: [
            button('One'),
            const SizedBox(height: 2000),
            dropdown('Size'),
          ],
        ),
      ),
      ['One'],
      <String>[],
    ),
  ]) {
    testWidgets('a DropdownMenu $name passes the keyboard checks', (
      tester,
    ) async {
      setViewport(tester, phonePortrait);
      final stops = [
        ...before.map(find.text),
        ..._menuStops(),
        ...after.map(find.text),
      ];
      for (final check in [
        () => expectTabOrder(tester, stops),
        () => expectReverseTabOrder(tester, stops),
        () => expectFocusVisible(tester, stopCount: stops.length),
        () => expectFocusInView(tester, stopCount: stops.length),
      ]) {
        await pumpPage(tester, const SizedBox());
        await pumpPage(tester, page);
        await check();
      }
    }, variant: platforms);
  }

  testWidgets('a stop that matches both copies says what to do', (
    tester,
  ) async {
    await pumpPage(tester, dropdown('Size'));
    for (final stop in [find.text('Size'), find.byType(IconButton)]) {
      for (final check in [expectTabOrder, expectReverseTabOrder]) {
        final message = await failureOf(() => check(tester, [stop]));
        expect(message, contains('matches 2 widgets, and must match one'));
        expect(message, contains('find the button inside its TextField'));
      }
    }
  });

  testWidgets('a DropdownMenu under a bar is reported as hidden', (
    tester,
  ) async {
    await pumpPage(
      tester,
      Stack(
        children: [
          dropdown('Size'),
          const Positioned.fill(child: ColoredBox(color: Colors.red)),
        ],
      ),
    );
    await expectFails(() => expectFocusInView(tester, stopCount: 1), 'hidden');
  });

  testWidgets('only the button of a DropdownMenu under a bar is reported as '
      'hidden', (tester) async {
    await pumpPage(tester, Center(child: dropdown('Size')));
    final covered = tester.getRect(_button);
    await pumpPage(
      tester,
      Stack(
        children: [
          Center(child: dropdown('Size')),
          Positioned.fromRect(
            rect: covered,
            child: const ColoredBox(color: Colors.red),
          ),
        ],
      ),
    );
    await expectFails(() => expectFocusInView(tester, stopCount: 1), 'hidden');
  });

  testWidgets('showsFocus gets the button that is drawn', (tester) async {
    await pumpPage(tester, dropdown('Size'));
    await expectFocusShown(
      tester,
      stopCount: 1,
      showsFocus: (context) =>
          context.findAncestorWidgetOfExactType<TextField>() != null,
    );
  });
}
