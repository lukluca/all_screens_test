import 'dart:io';

import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the Roboto that comes with Flutter. The default test font draws solid
/// squares, which hide what happens around thin letters.
Future<void> loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  );
  final bytes = await file.readAsBytes();
  final loader = FontLoader('Roboto')
    ..addFont(Future.syncValue(ByteData.sublistView(bytes)));
  await loader.load();
}

/// Pumps [body] as a page of a Material app.
Future<void> pumpPage(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: body)));
  await tester.pumpAndSettle();
}

/// A text button called [label].
Widget button(String label) => TextButton(onPressed: () {}, child: Text(label));

/// A dropdown menu called [label].
Widget dropdown(String label) => DropdownMenu<int>(
  label: Text(label),
  dropdownMenuEntries: const [
    DropdownMenuEntry(value: 1, label: 'Small'),
    DropdownMenuEntry(value: 2, label: 'Large'),
  ],
);

/// The button of the [dropdown] called [label]. The menu builds a second one,
/// not drawn, outside its field.
Finder dropdownButton(String label) => find.descendant(
  of: find.widgetWithText(TextField, label),
  matching: find.byType(IconButton),
);

/// A scrolling form with a title, two fields and a submit button.
final formScreen = ScreenCase(
  'form',
  (tester) => pumpPage(
    tester,
    SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 56),
          const Text('Title'),
          const TextField(decoration: InputDecoration(labelText: 'Email')),
          const TextField(decoration: InputDecoration(labelText: 'Password')),
          const SizedBox(height: 300),
          SizedBox(width: 200, child: button('Submit')),
        ],
      ),
    ),
  ),
  focusStops: [
    () => find.text('Email'),
    () => find.text('Password'),
    () => find.text('Submit'),
  ],
);

/// A dialog with two actions, above a page with a button.
final dialogScreen = ScreenCase('dialog', modal: AlertDialog, (tester) async {
  await pumpPage(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Sure?'),
            actions: [button('No'), button('Yes')],
          ),
        ),
        child: const Text('Open'),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}, focusStops: [() => find.text('No'), () => find.text('Yes')]);

/// A modal bottom sheet with two actions, above a page with a button.
final sheetScreen = ScreenCase('sheet', modal: BottomSheet, (tester) async {
  await pumpPage(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          builder: (_) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [button('Share'), button('Delete')],
          ),
        ),
        child: const Text('Open'),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}, focusStops: [() => find.text('Share'), () => find.text('Delete')]);
