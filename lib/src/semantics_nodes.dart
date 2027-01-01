import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The render object each semantics node comes from.
Map<SemanticsNode, RenderObject> semanticsOwners(RenderObject root) {
  final owners = <SemanticsNode, RenderObject>{};
  void visit(RenderObject object) {
    if (object.debugSemantics case final node?) {
      owners[node] = object;
    }
    object.visitChildren(visit);
  }

  visit(root);
  return owners;
}

/// Where [node] is in the window, in physical pixels.
Rect rectInWindow(SemanticsNode node) {
  var rect = node.rect;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }
  return rect;
}

/// The semantics node that [object] is a part of.
SemanticsNode? nodeOf(RenderObject object) {
  for (final at in withParents(object)) {
    if (at.debugSemantics case var node?) {
      while (node.isMergedIntoParent && node.parent != null) {
        node = node.parent!;
      }
      return node;
    }
  }
  return null;
}

/// [object] and all that is around it, innermost first.
Iterable<RenderObject> withParents(RenderObject object) sync* {
  for (RenderObject? at = object; at != null; at = at.parent) {
    yield at;
  }
}

/// The semantics nodes that are only a `SelectableText`.
///
/// To a screen reader it is a read-only text field with no name that can be
/// long pressed, but it is a text, not a control: its value is all there is to
/// read. One whose node can also be tapped shares it with a control, and is not
/// among these.
Set<SemanticsNode> selectableTextNodes() => {
  for (final element in find.byWidgetPredicate(_isSelectableText).evaluate())
    if (element.findRenderObject() case final object?)
      if (nodeOf(object) case final node?
          when !node.getSemanticsData().hasAction(SemanticsAction.tap))
        node,
};

/// The semantics nodes of the read-only text fields with an `onTap`, such as
/// one that opens a date picker.
///
/// Flutter gives them no tap action, although a tap does something.
Set<SemanticsNode> tappableReadOnlyFieldNodes() => {
  for (final element in find.byType(EditableText).evaluate())
    if ((element.widget as EditableText).readOnly && _isInFieldWithTap(element))
      if (element.findRenderObject() case final object?)
        if (nodeOf(object) case final node? when _isEnabledField(node)) node,
};

/// Whether the node is a field that takes taps and is in the window.
///
/// A field left out of the semantics has no node: the one around it is not a
/// field.
bool _isEnabledField(SemanticsNode node) {
  final flags = node.getSemanticsData().flagsCollection;
  return flags.isTextField &&
      flags.isEnabled != Tristate.isFalse &&
      !flags.isHidden;
}

bool _isInFieldWithTap(Element editable) {
  var hasTap = false;
  editable.visitAncestorElements((ancestor) {
    final isField = _textFields.contains('${ancestor.widget.runtimeType}');
    hasTap = isField && _hasOnTap(ancestor.widget);
    return !isField;
  });
  return hasTap;
}

/// By name, as in [_isSelectableText]. The other fields of Material and
/// Cupertino, such as a `TextFormField`, build one of these.
const _textFields = {'TextField', 'CupertinoTextField'};

bool _hasOnTap(Widget field) {
  try {
    return (field as dynamic).onTap != null;
    // A widget of the app with the same name may have no `onTap`.
    // ignore: avoid_catching_errors
  } on NoSuchMethodError {
    return false;
  }
}

/// By name, since each design system library has its own: this package does not
/// depend on them.
bool _isSelectableText(Widget widget) =>
    '${widget.runtimeType}' == 'SelectableText';
