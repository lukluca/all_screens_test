## 0.1.0

- First version: keyboard navigation, focus in view, large text, truncated
  text, text growth, focused field contrast, tap targets, screen reader names,
  layout, on-screen keyboard, maximum width and title position, run on a list
  of `ScreenCase`.
- `testFocusedFieldContrast` checks the value of a filled field too.
- `renderedContrast` leaves out what is outside the window: a text flush with
  its edge no longer reads as 21:1.
- `testFocusedFieldContrast` and `testMaxWidth` fail when their type or finder
  matches on no screen at all. `testFoundSomewhere` and `expectFoundSomewhere`
  do the same for an app's own checks.
- `testTitlePosition` throws an `ArgumentError` for a screen that is not in
  `titles`. Name it in `withoutTitle` to leave it out.
- `testTapTargets` and `testScreenReaderNames` scroll through the page, and no
  longer miss what is below the fold.
- The checks on field contrast, text growth, truncated text, maximum width and
  overflows scroll through the page too, and no longer miss what is below the
  fold of a lazy list, such as a `ListView`. So does `testFoundSomewhere`.
- **Breaking:** `expectMaxWidth` takes the tester first and returns a `Future`,
  to scroll through the page. Await it.
- `expectTapTargets` checks a screen that is already open.
- Keyboard navigation accepts a screen with no focus stops, and fails when Tab
  reaches a control on it.
- Keyboard navigation supports lazy lists, such as a `ListView`.
- Keyboard navigation reports an undeclared control around a declared stop.
- `showsFocus` is optional in `testKeyboardNavigation`: without it, the pixels of
  each control are compared with and without focus. `expectFocusVisible` does
  the same on a screen that is already open.
- The `showsFocus` example reads the border of the focus ring. It only checked
  that the ring exists, and passed even if the ring was never drawn.
- The text growth check measures text at the size drawn on screen: a text
  shrunk back by a parent, such as a `FittedBox`, no longer passes.
- `testLayout` and `testLargeText` cover a window 320 px wide, as WCAG 1.4.10
  asks. Each window is a public constant, such as `smallestPhonePortrait`.
- `testSoftKeyboard` reaches the fields and the submit button below the fold of
  a `ListView`.
- The docs of `FormCase` ask for a finder of the whole submit button: with one
  of its label, a button half under the keyboard passes.
