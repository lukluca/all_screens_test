## Unreleased

- `testFocusedFieldContrast` and `testMaxWidth` fail when their type or finder
  matches on no screen at all. `testFoundSomewhere` and `expectFoundSomewhere`
  do the same for an app's own checks.
- **Breaking:** `testTitlePosition` throws an `ArgumentError` for a screen that
  is not in `titles`. Name it in the new `withoutTitle` to leave it out.

## 0.1.0

- First version: keyboard navigation, focus in view, large text, truncated
  text, text growth, focused field contrast, tap targets, screen reader names,
  layout, on-screen keyboard, maximum width and title position, run on a list
  of `ScreenCase`.
