# all_screens_test

Runs the same accessibility checks on every screen of a Flutter app, in plain widget tests. The app lists its screens once; a screen added to the list is covered by every check.

| Function | Checks, per screen and window | WCAG 2.2 |
| --- | --- | --- |
| `testKeyboardNavigation` | Tab and Shift+Tab walk the declared controls in order with no trap, each one shows its focus, focus stays inside a dialog | 2.1.1, 2.1.2, 2.4.3, 2.4.7 |
| `testLargeText` | at 1.5x and 2x text nothing overflows and every control receives a tap | 1.4.4, 1.4.10 |
| `testLayout` | the same, from a small landscape phone to a large desktop window | 1.3.4, 1.4.10 |
| `testSoftKeyboard` | the field being typed into and the submit button stay above the on-screen keyboard | |
| `testMaxWidth` | no widget of a kind is wider than a limit | |
| `testTitlePosition` | the title starts at the same height on every screen | |

## Use

```yaml
dev_dependencies:
  all_screens_test: ^0.1.0
```

List the screens, each with a way to open it and the controls Tab must reach, in order:

```dart
final screens = [
  ScreenCase(
    'sign in',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SignInPage()));
      await tester.pumpAndSettle();
    },
    focusStops: [
      () => find.text('Email'),
      () => find.text('Password'),
      () => find.text('Sign in'),
    ],
  ),
];
```

Then run the checks on the list:

```dart
void main() {
  testLayout(screens, textField: TextField);
  testLargeText(screens, textField: TextField);
  testKeyboardNavigation(
    screens,
    dialog: AlertDialog,
    showsFocus: (context) =>
        context.findAncestorWidgetOfExactType<MyFocusRing>() != null,
  );
}
```

- **Widget types** are given by the app (`textField`, `dialog`), so the package works with any design system and depends only on Flutter.
- **Text scale and window** come from the tester. A `MediaQuery` in the app or in `open` that fixes the text scale hides the large-text problems.
- **Fonts:** load the app's own fonts in `setUpAll`. The default test font is wider than real ones.
- **One screen only:** every check is also an `expect...` function, such as `expectTabOrder`, for a screen that is already open.

## Limits

- Text shortened by an ellipsis is not reported.
- The Tab order is read as a circle from the first stop. With two stops, a swapped order looks the same.
- The on-screen keyboard is only the space it takes, not a real keyboard.
- These checks do not replace a walkthrough on a device with a screen reader.
