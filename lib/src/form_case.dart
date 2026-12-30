import 'package:all_screens_test/src/screen_case.dart';
import 'package:flutter_test/flutter_test.dart';

/// A screen with text fields and the control that submits them.
class FormCase {
  /// Creates a form case for [screen], submitted by [submit].
  const FormCase(this.screen, {required this.submit});

  /// The screen that holds the form.
  final ScreenCase screen;

  /// Finds the control that submits the form.
  ///
  /// It must find the whole button, such as
  /// `find.widgetWithText(FilledButton, 'Send')`, and not only its label: a
  /// button half under the keyboard can have its label above it.
  final Finder Function() submit;
}
