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

/// By name, since each design system library has its own: this package does not
/// depend on them.
bool _isSelectableText(Widget widget) =>
    '${widget.runtimeType}' == 'SelectableText';
