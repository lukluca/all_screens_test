import 'package:flutter/widgets.dart';

/// Whether [element] is inside a widget whose type is one of [types]. Types
/// are matched exactly, not by a supertype.
bool isInsideType(Element element, Set<Type> types) {
  var inside = false;
  element.visitAncestorElements((ancestor) {
    inside = types.contains(ancestor.widget.runtimeType);
    return !inside;
  });
  return inside;
}
