## 0.1.0

First version. The app lists its screens once, as `ScreenCase`s, and each
function runs one check on all of them:

- `testKeyboardNavigation`: Tab and Shift+Tab walk the declared controls in
  order, with no trap and no undeclared control, and each one shows its focus.
  A failure names the control, and says when a lazy list had not built it.
  A screen with no controls is supported. Focus shows when it changes the pixels
  of a control, or as the app asks with `showsFocus`. An animation near the
  control, such as a progress indicator, does not count. Focus stays inside a
  modal case, which names the widget that contains it, such as
  `modal: AlertDialog` or `modal: BottomSheet`.
- `testFocusInView`: the focused control is not hidden.
- `testLayout` and `testLargeText`: nothing overflows and every declared control
  receives a tap, in windows from 320 px wide, as WCAG 1.4.10 asks, to a large
  desktop. Each window is a public constant, such as `smallestPhonePortrait`.
- `testTruncatedText` and `testTextGrowth`: larger text is not cut, and grows as
  drawn on screen, even inside a parent that shrinks it, such as a `FittedBox`.
  A text that disappears at the larger size is reported, unless it is listed in
  `mayDisappear`. The texts inside the widgets in `mayStopGrowing`, such as
  `{AppBar, NavigationBar}`, may grow less: Material limits them.
- `testFocusedFieldContrast`: the label and the value of a focused field are
  readable.
- `testTapTargets` and `testScreenReaderNames`: every control is large enough
  and has a name.
- `testSoftKeyboard`: the fields and the submit button of a `FormCase` stay
  above the on-screen keyboard. Of a field taller than the room left, only the
  line being typed into must be visible.
- `testMaxWidth` and `testTitlePosition`: widths and titles are consistent. A
  screen with no title is named in `withoutTitle`.

Also:

- What is below the fold is checked too, in lazy lists such as a `ListView`
  included. The README lists the limits.
- `textFields` takes every type of text field the app has, such as
  `{TextField, CupertinoTextField}`. `testFocusedFieldContrast` and
  `testSoftKeyboard` fail on a field of a type that is not listed.
- `testFocusedFieldContrast` and `testMaxWidth` fail when they match on no
  screen at all. `testFoundSomewhere` does the same for an app's own checks.
- Each check is also an `expect...` function, for a screen that is already open.
