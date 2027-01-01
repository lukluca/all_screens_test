import 'package:flutter/rendering.dart';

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
