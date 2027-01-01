/// Runs the same accessibility checks on every screen of an app.
///
/// The app lists its screens once, as `ScreenCase`s; each `test...` function
/// registers a widget test per screen and window. The `expect...` functions
/// are the same checks for a screen that is already open.
library;

export 'src/each_screen.dart';
export 'src/field_contrast.dart';
export 'src/focus_in_view.dart';
export 'src/focus_visible.dart';
export 'src/form_case.dart';
export 'src/found_somewhere.dart';
export 'src/keyboard_navigation.dart';
export 'src/large_text.dart';
export 'src/layout.dart';
export 'src/screen_case.dart';
export 'src/semantics_checks.dart';
export 'src/soft_keyboard.dart';
export 'src/tap_only.dart';
export 'src/text_fields.dart';
export 'src/text_growth.dart';
export 'src/title_position.dart';
export 'src/truncated_text.dart';
export 'src/viewports.dart';
