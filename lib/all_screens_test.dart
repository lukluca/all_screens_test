/// Runs the same accessibility checks on every screen of an app.
///
/// The app lists its screens once, as `ScreenCase`s; each `test...` function
/// registers a widget test per screen and window. The `expect...` functions
/// are the same checks for a screen that is already open.
library;

export 'src/form_case.dart';
export 'src/keyboard_navigation.dart';
export 'src/large_text.dart';
export 'src/layout.dart';
export 'src/screen_case.dart';
export 'src/soft_keyboard.dart';
export 'src/title_position.dart';
export 'src/viewports.dart';
