// Flutter's tap target guidelines are all MinimumTapTargetGuideline, which it
// marks as for tests only: this package runs in tests.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:all_screens_test/src/tolerance.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Expects what is in the window to meet [guideline].
///
/// Flutter's own tap target guidelines are measured by [_smallTapTargets]; a
/// subclass of theirs may evaluate in its own way, so it is left to it.
Future<void> expectMeetsGuideline(
  WidgetTester tester,
  AccessibilityGuideline guideline,
) async {
  if (guideline is MinimumTapTargetGuideline &&
      guideline.runtimeType == MinimumTapTargetGuideline) {
    expect(
      _smallTapTargets(tester, guideline),
      isEmpty,
      reason: guideline.description,
    );
  } else {
    await expectLater(tester, meetsGuideline(guideline));
  }
}

/// The controls in the window that [guideline] finds too small, described.
///
/// It measures them here instead of calling [guideline], which takes a control
/// that is partly scrolled out of an area below an app bar for a small one,
/// and skips the small ones at the end of that area.
List<String> _smallTapTargets(
  WidgetTester tester,
  MinimumTapTargetGuideline guideline,
) {
  final small = <String>[];
  for (final view in tester.binding.renderViews) {
    final window = Offset.zero & view.flutterView.physicalSize;
    final pixelRatio = view.flutterView.devicePixelRatio;
    final owners = _semanticsOwners(view);

    void visit(SemanticsNode node) {
      node.visitChildren((child) {
        visit(child);
        return true;
      });
      if (node.isMergedIntoParent || guideline.shouldSkipNode(node)) {
        return;
      }
      final rect = _rectInWindow(node);
      final owner = owners[node];
      if (_touchesEdge(rect, window) ||
          owner != null && _isPartlyScrolledOut(owner)) {
        return;
      }
      final size = rect.size / pixelRatio;
      if (size.width < guideline.size.width - tolerance ||
          size.height < guideline.size.height - tolerance) {
        small.add(
          '$node: expected tap target size of at least ${guideline.size}, '
          'but found $size\nSee also: ${guideline.link}',
        );
      }
    }

    visit(view.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  return small;
}

/// The render object each semantics node comes from.
Map<SemanticsNode, RenderObject> _semanticsOwners(RenderObject root) {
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
Rect _rectInWindow(SemanticsNode node) {
  var rect = node.rect;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }
  return rect;
}

/// Whether an edge of [window] may cut [rect], so that its size is not known.
///
/// What goes from the left edge to the right one is as wide as it can be, and
/// its height is whole: such is a row of a `ListView` with no padding, which
/// takes the tap of the control inside it.
bool _touchesEdge(Rect rect, Rect window) {
  final left = rect.left <= window.left + tolerance;
  final right = rect.right >= window.right - tolerance;
  return left != right ||
      rect.top <= window.top + tolerance ||
      rect.bottom >= window.bottom - tolerance;
}

/// Whether a scrolling area around [object], or a header pinned in it, cuts a
/// part of it.
bool _isPartlyScrolledOut(RenderObject object) {
  var child = object;
  for (var at = object.parent; at != null; at = at.parent) {
    if (at is RenderAbstractViewport) {
      final clip = at.describeApproximatePaintClip(child);
      final rect = MatrixUtils.transformRect(
        object.getTransformTo(at),
        object.semanticBounds,
      );
      if (clip != null &&
          (rect.left < clip.left - tolerance ||
              rect.top < clip.top - tolerance ||
              rect.right > clip.right + tolerance ||
              rect.bottom > clip.bottom + tolerance)) {
        return true;
      }
    }
    child = at;
  }
  return false;
}
