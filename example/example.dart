// The checks on an app with one screen and one dialog.
//
// In an app, the widgets live in `lib/` and `main` in a file of `test/`.
// Here everything is in one file: `flutter test example/example.dart`.

import 'package:all_screens_test/all_screens_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every screen of the app, once. A screen added here gets every check.
final screens = [
  ScreenCase(
    'sign in',
    openSignIn,
    focusStops: [
      () => find.text('Email'),
      () => find.text('Password'),
      () => find.text('Help'),
      () => find.text('Sign in'),
    ],
  ),
  ScreenCase(
    'help dialog',
    (tester) async {
      await openSignIn(tester);
      await tester.ensureVisible(find.text('Help'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help'));
      await tester.pumpAndSettle();
    },
    modal: AlertDialog,
    focusStops: [() => find.text('Contact us'), () => find.text('Close')],
  ),
];

/// Builds everything from scratch, so that a check can open the screen twice.
Future<void> openSignIn(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: SignInPage()));
  await tester.pumpAndSettle();
}

void main() {
  testLayout(screens, textFields: {TextField});
  testLargeText(screens, textFields: {TextField});
  testTruncatedText(screens);
  testTextGrowth(screens);
  testFocusedFieldContrast(screens, textFields: {TextField});
  testTapTargets(screens);
  testScreenReaderNames(screens);
  testFocusInView(screens);
  testKeyboardNavigation(screens, showsFocus: showsRing);
  testTapOnlyControls(screens);
  testSoftKeyboard(
    [
      FormCase(
        screens.named('sign in'),
        // The whole button: its label alone may fit above the keyboard.
        submit: () => find.widgetWithText(FilledButton, 'Sign in'),
      ),
    ],
    textFields: {TextField},
  );
}

/// Whether the ring around the control at [context] is the only one drawn.
///
/// It reads the border, since the [FocusRing] itself is always in the tree. A
/// ring that is never drawn fails, and so does one drawn without focus.
bool showsRing(BuildContext context) {
  final boxes = find.descendant(
    of: find.byType(FocusRing),
    matching: find.byType(DecoratedBox),
  );
  final drawn = [
    for (final box in boxes.evaluate())
      if (box.widget case DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(border: Border(:final top)),
      ) when top.width > 0 && top.color.a > 0)
        box.findAncestorWidgetOfExactType<FocusRing>(),
  ];
  return drawn.length == 1 &&
      drawn.single == context.findAncestorWidgetOfExactType<FocusRing>();
}

/// The screen under test.
class SignInPage extends StatelessWidget {
  /// Creates the page.
  const SignInPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          spacing: 16,
          children: [
            const FocusRing(
              child: TextField(decoration: InputDecoration(labelText: 'Email')),
            ),
            const FocusRing(
              child: TextField(
                obscureText: true,
                decoration: InputDecoration(labelText: 'Password'),
              ),
            ),
            FocusRing(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const HelpDialog(),
                ),
                child: const Text('Help'),
              ),
            ),
            FocusRing(
              child: FilledButton(
                onPressed: () {},
                child: const Text('Sign in'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The dialog under test.
class HelpDialog extends StatelessWidget {
  /// Creates the dialog.
  const HelpDialog({super.key});

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Need help?'),
    content: const Text('We can reset your password.'),
    actions: [
      FocusRing(
        child: TextButton(onPressed: () {}, child: const Text('Contact us')),
      ),
      FocusRing(
        child: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ),
    ],
  );
}

/// Draws a border around [child] while it has the keyboard focus.
class FocusRing extends StatefulWidget {
  /// Creates a ring around [child].
  const FocusRing({required this.child, super.key});

  /// The control that takes the focus.
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(
          width: 2,
          color: _focused
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
        ),
      ),
      child: widget.child,
    ),
  );
}
