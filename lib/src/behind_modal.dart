import 'package:all_screens_test/src/tolerance.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Whether [element] is behind a modal, such as a dialog, a modal bottom sheet
/// or an open drawer: the user cannot reach it until that closes.
///
/// What is covered in another way, as by a fixed bar, is not behind.
bool isBehindModal(Element element) =>
    _isBehindRoute(element) || _isBehindBarrier(element);

/// Whether the page of [element] has another route over it.
///
/// The navigators around the page count too: a dialog usually opens over all of
/// them.
bool _isBehindRoute(Element element) {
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

/// Whether a barrier is drawn over [element] and over all that is around it, up
/// to what holds them both.
///
/// An open drawer is not a route. Its barrier, as a [ModalBarrier], is a
/// [BlockSemantics]: it hides from screen readers what is drawn before it. One
/// that covers only a part, such as a bar, leaves the rest within reach.
bool _isBehindBarrier(Element element) {
  var child = element.renderObject;
  var parent = child?.parent;
  while (child != null && parent != null) {
    final area = _inWindow(parent);
    var isOver = false;
    var isCovered = false;
    // In paint order, without what is not shown.
    parent.visitChildrenForSemantics((sibling) {
      if (isOver) {
        isCovered = isCovered || _hasBarrierOver(sibling, area);
      }
      isOver = isOver || sibling == child;
    });
    if (isCovered) {
      return true;
    }
    child = parent;
    parent = child.parent;
  }
  return false;
}

/// Whether [object] is, or contains, a barrier that covers [area].
bool _hasBarrierOver(RenderObject object, Rect area) {
  if (object is RenderBlockSemantics && object.blocking) {
    final barrier = _inWindow(object).inflate(tolerance);
    if (barrier.contains(area.topLeft) && barrier.contains(area.bottomRight)) {
      return true;
    }
  }
  var found = false;
  object.visitChildrenForSemantics((child) {
    found = found || _hasBarrierOver(child, area);
  });
  return found;
}

Rect _inWindow(RenderObject object) => MatrixUtils.transformRect(
  object.getTransformTo(null),
  object is RenderBox ? Offset.zero & object.size : object.paintBounds,
);
