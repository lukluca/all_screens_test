# all_screens_test

A Dart package that runs accessibility checks on every screen of a Flutter app, in widget tests. `README.md` is the reference for what each check does and for its limits; this file is for who changes the code.

## Commands

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter test example/example.dart
```

CI runs them on the version in `.fvmrc` and on the minimum in `pubspec.yaml` (the format only on the first).

## How it is made

- Each check is a `test...` function, which registers a test per screen and window, over an `expect...` function for a screen already open. New public files are exported in `lib/all_screens_test.dart`.
- The package depends only on Flutter. Widgets of `material_ui` and `cupertino_ui` are given by the app as types, or recognised by the name of their type, such as `SelectableText`. Those two packages are for tests only.
- Shared rules have one home. Use them instead of a new one:
  - `scroll_through.dart`: goes through every scrolling area, lazy lists included, and puts it back;
  - `settle.dart`: waits for animations. Not `pumpAndSettle`, which times out on an endless one;
  - `focused_control.dart`: where the focused control is drawn, also when it is built twice;
  - `semantics_nodes.dart`: from a semantics node to its widget and back;
  - `behind_modal.dart`, `shown.dart`, `paragraphs.dart`: what the user can see or reach;
  - `tolerance.dart`: compare positions and sizes with it, never exactly.

## What past reviews taught

- The worst bug here is a check that passes without checking. When something is skipped, ask whether a broken screen could now pass, and fail with a message if nothing was checked.
- The next worst is a false alarm the app cannot fix. Try a change on real Material and Cupertino widgets, at 1x and 2x, with the Roboto font as well as the test font.
- A fix often moves the bug. Try what is next to it: a dialog opened by a field, a nested navigator, a drawer, a lazy list, a transparent field that takes taps, other platforms.
- Semantics flags can be wrong: a button in an `ExcludeFocus` still says that it can take focus. Check against the widget or the render object.
- A rule that is right for a text may be wrong for a field or a control.

## Conventions

- A fix comes with a test that fails without it, and with the README limits and `CHANGELOG.md` updated when what the user sees changes. Until 0.1.0 is published, everything goes in its entry.
- English, in short and plain sentences, in code, docs, issues and pull requests.
- Titles of commits and pull requests follow Conventional Commits. Pull requests are squashed into `main`.
