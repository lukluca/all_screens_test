# all_screens_test

Runs the same accessibility checks on every screen of a Flutter app, in plain widget tests. The app lists its screens once; a screen added to the list is covered by every check.

| Function | Checks, per screen and window | WCAG 2.2 |
| --- | --- | --- |
| `testKeyboardNavigation` | Tab and Shift+Tab walk the declared controls in order with no trap, each one shows its focus, focus stays inside a modal | 2.1.1, 2.1.2, 2.4.3, 2.4.7 |
| `testTapOnlyControls` | every control that can be tapped can take keyboard focus too | 2.1.1 |
| `testLargeText` | at 1.5x and 2x text nothing overflows and every control receives a tap | 1.4.4, 1.4.10 |
| `testTruncatedText` | no text is cut at 2x that was whole at 1x | 1.4.4 |
| `testTextGrowth` | every text, the value of a field included, grows to 2x with the size the user chose, and none disappears | 1.4.4 |
| `testFocusedFieldContrast` | the label and the value of a focused field, read-only ones included, have a contrast of 4.5:1 | 1.4.3 |
| `testTapTargets` | every control is large enough to tap, 48x48 by default | 2.5.8 |
| `testScreenReaderNames` | every control, sliders included, and text field has a name for a screen reader | 4.1.2 |
| `testFocusInView` | the focused control is not hidden by a fixed bar, the on-screen keyboard or the edge of the window | 2.4.11 |
| `testLayout` | the same at 1x text, from a phone 320 wide to a large desktop window | 1.3.4, 1.4.10 |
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

Then run the checks on the list ([`example/example.dart`](example/example.dart) is a complete file to run):

```dart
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
}
```

Without `showsFocus`, the check compares the pixels of each control with and without focus, and fails when nothing changes. Any change is enough, such as the shade Material draws on a focused button.

Give `showsFocus` to ask for more, such as the app's own focus ring on every control. It must read what the app draws on focus. Here `FocusRing` is a widget of the app that draws a border around a control, transparent without focus:

```dart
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
```

Do not only check that the ring exists, as in `context.findAncestorWidgetOfExactType<FocusRing>() != null`: it is in the tree with or without focus, so the test would pass even if it were never drawn.

- **A screen with no controls**, such as a splash screen, has `focusStops: const []`: Tab must then reach nothing.
- **A `DropdownMenu`** builds its label and its button twice and draws them once, so `find.text('Size')` and `find.byType(IconButton)` match two widgets, and a focus stop must match one. The copy that is not drawn is outside the `TextField` of the menu. Find the button inside it:

  ```dart
  () => find.descendant(
    of: find.widgetWithText(TextField, 'Size'),
    matching: find.byType(IconButton),
  ),
  ```

  On a desktop platform the field of the menu takes focus too, right after the button: declare `find.widgetWithText(TextField, 'Size')` as the next stop. Widget tests run as Android unless they set another platform.
- **A modal**, such as a dialog or a bottom sheet, names the widget that contains it: `ScreenCase(..., modal: AlertDialog)`, or `modal: BottomSheet` for one opened by `showModalBottomSheet`. It must be on the screen, and focus must stay inside it. Different kinds of modal go in the same list.
- **A form in a modal or in an open drawer:** `testSoftKeyboard` and `testFocusedFieldContrast` skip the text fields of the page behind it.
- **A field that opens something when tapped**, such as a date picker or a search view: `testSoftKeyboard` closes it, without a result, and goes on with the next field. The text fields inside what it opened are not checked: give it a `FormCase` of its own.
- **Widget types** are given by the app (`textFields`, `modal`), so the package works with any design system and depends only on Flutter.
- **Several types of text field** are listed together: `textFields: {TextField, CupertinoTextField}`. `testFocusedFieldContrast` and `testSoftKeyboard` fail on a field of a type that is not listed, instead of skipping it. A `SelectableText` counts as a field for the contrast, and the keyboard check leaves read-only fields of other types out.
- **A `SelectableText`** is a text and not a control for `testTapTargets` and `testScreenReaderNames`: it may be of any size, and needs no name. A read-only `TextField` still needs a name, and `testTapTargets` measures it when it has an `onTap`, such as one that opens a date picker.
- **`open` must be repeatable:** `testTextGrowth` and `testTruncatedText` call it two or more times in one test, and `testFocusedFieldContrast` and `testMaxWidth` open several screens in one. State kept outside the widget tree, such as a global store or a router, carries over unless `open` creates or resets it.
- **Endless animations:** on a screen with one, such as a `CircularProgressIndicator`, `pumpAndSettle` times out. In `open`, call `await tester.pump(const Duration(seconds: 1))` after `pumpWidget` instead. The checks wait for the animations for 2 seconds at most.
- **Text scale and window** come from the tester. A `MediaQuery` in the app or in `open` that fixes the text scale hides the large-text problems.
- **Fonts:** load the app's own fonts in `setUpAll`. The default test font is wider than real ones.
- **Themes:** contrast is read in the theme the screens open with. An app with several themes calls `testFocusedFieldContrast` once per theme, inside a `group`.
- **Nothing to check:** `testFocusedFieldContrast` and `testMaxWidth` pass on a screen with no match, but one more test fails when the type or finder matches on no screen at all.
- **Texts that may disappear:** `testTextGrowth` fails on a text shown at 1x and nowhere on the page at 2x. List the ones that go for a good reason, such as a label with a shorter version, as whole texts: `testTextGrowth(screens, mayDisappear: {'Add to favourites'})`. A text that changes each time the screen opens, such as a time, is ignored without listing it.
- **Texts that Material limits:** `testTextGrowth` fails on the title of an `AppBar` and on the labels of a `NavigationBar`, which Material lets grow to about 1.3 times only. This is a real limit for WCAG 1.4.4. An app that accepts it leaves out the texts inside those widgets: `testTextGrowth(screens, mayStopGrowing: {AppBar, NavigationBar})`. They are still reported if they disappear.
- **Controls that work with a tap only:** `testKeyboardNavigation` cannot know of a control that is neither declared nor reached by Tab, such as a `GestureDetector` with an `onTap`. `testTapOnlyControls` reports it. List the exceptions, such as a tap that repeats what another control does, or one on the page that closes the keyboard: `testTapOnlyControls(screens, mayBeTapOnly: [() => find.byKey(const Key('page'))])`. Each finder leaves out the control that the matched widget is, is the label of, or contains. A control inside one left out is still reported. `CupertinoListTile` and `CupertinoDialogAction` are reported for a real reason: they cannot take focus on their own. So are the buttons of a Material `MenuBar`: Tab does not reach them.
- **Submit button:** the `submit` of a `FormCase` finds the whole button, such as `find.widgetWithText(FilledButton, 'Sign in')`. With `find.text('Sign in')` only the label is measured, and a button half under the keyboard passes.
- **Fields taller than the room left:** on a phone in landscape the keyboard may leave less room than a field needs, such as one with a helper text or several lines. `testSoftKeyboard` then expects only the line being typed into to be visible.
- **Titles:** `testTitlePosition` needs a finder in `titles` for every screen. List the screens that have no title in `withoutTitle`.
- **One screen only:** every check is also an `expect...` function, such as `expectTabOrder`, for a screen that is already open.

## Limits

- `testTruncatedText` accepts a text that is already cut at 1x, since it may be meant to be. `await truncatedTexts(tester)` lists the cut texts of an open screen, without scrolling: of a lazy list, only those near the window.
- Cut text is found when it exceeds its lines, with or without an ellipsis, or when it needs more height or width than its box has, as in a `SizedBox` with a fixed height or with `softWrap: false`. A text that only lacks height is cut when something drawn is left out, by half a logical pixel or more: letters, underline or background. Blank space above and below the letters does not count, so the result depends on the font: load the one the app uses. Otherwise, less than one logical pixel does not count. Text covered by another widget, or clipped by a parent that leaves it its full size, is not found, and neither is text that leaves its box with `TextOverflow.visible`.
- `testTruncatedText`, `testTextGrowth` and `testFocusedFieldContrast` leave out a text that is hidden but keeps its room, with an opacity of 0 or with a `Visibility` or `SliverVisibility`, such as an error message not shown yet. To check it, add a `ScreenCase` that opens with the text shown.
- `testSoftKeyboard` leaves out a text field that is hidden but keeps its room: in a `Visibility` or `SliverVisibility` that is not visible, or with an opacity of 0 where it does not take taps, as inside an `IgnorePointer`. A field with an opacity of 0 that takes taps, such as one over the boxes of a one-time code, is checked. A hidden field of a type that is not in `textFields` is not reported. To check a hidden field, add a `FormCase` that opens with the field shown.
- `testTextGrowth` reports a text that is still reachable elsewhere at 2x, such as in a menu: list it in `mayDisappear`.
- `testTextGrowth` does not look for missing texts on a page with a list too long to be read to its end at 2x, such as an endless one.
- The Tab order is read as a circle from the first stop. With two stops, a swapped order looks the same.
- A lazy list, such as a `ListView`, must open at its start, with every item declared. After the last item, Tab may start again from the first item still built instead of the first of the list.
- A scrolling list below or above a fixed control can fail the Tab order for a real reason: Flutter mixes the items scrolled out of view with that control. A `FocusTraversalGroup` around the list fixes the app.
- Tab cannot go across a large gap in a lazy list, such as an empty space taller than what the list builds past the window: the control after the gap is not built yet, so Tab skips it. The Tab order fails for a real reason, and names the control. A `FocusTraversalGroup` does not fix this one: make the gap smaller, or use a list that builds everything, such as a `Column` in a `SingleChildScrollView`.
- `testTapOnlyControls` checks that a control can take focus, not that Tab reaches it or that a key activates it: declare it as a focus stop for the first. It does not report:
  - a link inside a text, made with a recognizer on a `TextSpan`, although Tab does not reach it;
  - a control left out of the semantics, as with `excludeFromSemantics`;
  - a control with a double tap (`onDoubleTap`), a long press or a drag only;
  - a control made with a `Listener`, which the semantics do not know of;
  - a `GestureDetector` that shares its semantics with a `Focus` around it, which may be there for another reason.
- The on-screen keyboard is only the space it takes, not a real keyboard.
- `testSoftKeyboard` accepts a read-only or disabled field under the keyboard, since it cannot be typed into.
- `testFocusedFieldContrast` skips a text with something over its centre that takes taps, even if it is transparent, wherever the page is scrolled to. A field in an `AbsorbPointer`, with a `GestureDetector` around it, is checked.
- `testLayout` and `testLargeText` accept a text field in an `AbsorbPointer` when a widget around it with the same size, such as a `GestureDetector`, takes the tap. With a padding between the two, declare the outer widget as the focus stop.
- The contrast check compares the two most frequent colours around a text, so a text over a picture or a gradient is not read well.
- Without `showsFocus`, a change that is hard to see counts as a visible focus.
- Without `showsFocus`, what an animation changes within 24 pixels of the control is left out, if it repeats within about 3 seconds. One that takes longer, or that a timer drives with no frame scheduled in between, can still count as a visible focus. A focus drawn only where the animation is fails, and needs `showsFocus`.
- `testFocusedFieldContrast` and `testTextGrowth` check the value of a field only if the screen opens with it filled.
- `testLayout` and `testLargeText` do not report a text field of a type that is not in `textFields`: they use the types only to go from a label to its whole field.
- `testTapTargets` skips links and controls that touch the edge of the window, as Flutter's own guidelines do. It does measure a control as wide as the window, unless it touches the top or the bottom: the first row of a list that starts at the top of the window is skipped.
- `testTapTargets` knows that a read-only field can be tapped only if it is a `TextField` or a `CupertinoTextField`, or is built with one, such as a `TextFormField`: Flutter does not tell a screen reader of the tap.
- `testTapTargets` measures a control alone in a row of a `ListView` as the whole row, since Flutter merges the two for a screen reader. A 20x20 control is reported in a row 20 high, with the size of the row, but not in a row 48 high.
- `testTapTargets`, `testScreenReaderNames`, `testTapOnlyControls`, `testFocusedFieldContrast`, `testTextGrowth`, `testTruncatedText`, `testMaxWidth`, `testSoftKeyboard`, `testLayout` and `testLargeText` scroll through every area the user can scroll, pages of a `PageView` or `TabBarView` included. They do not see:
  - what an area shows only by code, with `NeverScrollableScrollPhysics`;
  - what is more than 50 windows away from where a list opens, since a list can be endless;
  - for the size of a tap target, a control that is never whole in its area, such as one longer than the area.
- `testLayout` and `testLargeText` check the first match of a declared control that they reach. A second one far from it in a lazy list is not reported as doubled.
- These checks do not replace a walkthrough on a device with a screen reader.
