import 'package:flutter/widgets.dart';

/// Whether [element] is on a page that has another route over it, such as a
/// dialog or a modal bottom sheet: the user cannot reach it until that closes.
///
/// The navigators around the page count too: a dialog usually opens over all of
/// them. What is covered in another way, as by a fixed bar, is not behind.
bool isBehindModal(Element element) {
  var route = ModalRoute.of(element);
  while (route != null) {
    if (!route.isCurrent) {
      return true;
    }
    final navigator = route.navigator;
    route = navigator == null ? null : ModalRoute.of(navigator.context);
  }
  return false;
}
