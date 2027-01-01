## 0.1.0

First version. The app lists its screens once, as `ScreenCase`s, and each
function runs one check on all of them:

- `testKeyboardNavigation`: Tab and Shift+Tab walk the declared controls in
  order, with no trap and no undeclared control, and each one shows its focus.
  A failure names the controls that were not reached or are out of order.
  A screen with no controls is supported. Focus shows when it changes the pixels
  of a control, or as the app asks with `showsFocus`. An animation near the
  control, such as a progress indicator, does not count. Focus stays inside a
  modal case, which names the widget that contains it, such as
  `modal: AlertDialog` or `modal: BottomSheet`. A modal that is not on the
  screen fails.
- `testTapOnlyControls`: every control that can be tapped can take keyboard focus
  too. A control inside an `ExcludeFocus` cannot. The ones found by
  `mayBeTapOnly` are left out.
- `testFocusInView`: the focused control is not hidden. It fails when Tab reaches
  no control.
- The keyboard checks support a control built twice with one focus node and drawn
  once, such as the button of a Material `DropdownMenu`. A focus stop whose
  finder matches several widgets fails with a message that says what to do.
- `testLayout` and `testLargeText`: nothing overflows and every declared control
  receives a tap, in windows from 320 px wide, as WCAG 1.4.10 asks, to a large
  desktop. Each window is a public constant, such as `smallestPhonePortrait`.
  A field in an `AbsorbPointer` is accepted when a `GestureDetector` around it
  takes the tap, and a control when it can be scrolled out of a bar over the page.
- `testTruncatedText` and `testTextGrowth`: larger text is not cut, by its number
  of lines or by the size of its box, and grows as drawn on screen, even inside a
  parent that shrinks it, such as a `FittedBox`. A text that loses only the blank
  space around its letters is not cut. `testTextGrowth` reads the value of a text
  field and a `SelectableText` too.
  A hidden text that keeps its room, as with `Opacity` or `Visibility.maintain`,
  is not checked.
  A text that disappears at the larger size is reported, unless it is listed in
  `mayDisappear`. The texts inside the widgets in `mayStopGrowing`, such as
  `{AppBar, NavigationBar}`, may grow less: Material limits them.
- `testFocusedFieldContrast`: the label and the value of a focused field are
  readable, also when the field is in an `AbsorbPointer`, is taller than the
  window, or opens under a bar that the page scrolls below.
- `testTapTargets` and `testScreenReaderNames`: every control is large enough
  and has a name. A control as wide as the window, such as a row of a list with
  no padding, has its height measured. A control to adjust, such as a `Slider`,
  needs a name too: its value is not a name. A `SelectableText` is a text, not a
  control, and is left out of both. A read-only field with an `onTap` is
  measured too.
- `testSoftKeyboard`: the fields and the submit button of a `FormCase` stay
  above the on-screen keyboard. Of a field taller than the room left, only the
  line being typed into has to. The fields behind a modal or an open drawer are
  skipped, and so are the hidden ones. A transparent field that takes taps, such
  as one over the boxes of a one-time code, is not hidden. What a field opens
  when tapped, such as a date picker, is closed before the next one. A read-only
  or disabled field may be under the keyboard, as it cannot be typed into.
- `testMaxWidth` and `testTitlePosition`: widths and titles are consistent. A
  screen with no title is named in `withoutTitle`.

Also:

- What is below the fold is checked too, in lazy lists such as a `ListView`
  included. The README lists the limits.
- `textFields` takes every type of text field the app has, such as
  `{TextField, CupertinoTextField}`. `testFocusedFieldContrast` and
  `testSoftKeyboard` fail on a field of a type that is not listed, unless it is
  hidden.
- `testFocusedFieldContrast` and `testMaxWidth` fail when they match on no
  screen at all. `testFoundSomewhere` does the same for an app's own checks.
- Each check is also an `expect...` function, for a screen that is already open.
