import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A control that has keyboard focus: its element, and where it is in the
/// window.
typedef FocusedControl = ({Element element, Rect rect});

/// The node that has focus after Tab number [tab]. Fails when it is not on a
/// control: with nothing to focus, it is on the whole page.
FocusNode focusAfterTab(int tab) {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null || focus is FocusScopeNode) {
    fail('Tab $tab reached no control: $focus');
  }
  return focus;
}

/// The control that [focus] is on.
///
/// A widget can build a control twice with one [FocusNode], and draw only one
/// of the two, as Material's `DropdownMenu` does to measure its button. The
/// node then knows only the copy built last, which can be the one not drawn:
/// the copy that receives a tap is returned instead. When none does, as for a
/// control that is covered, it is the one the node knows.
FocusedControl focusedControl(WidgetTester tester, FocusNode focus) {
  final known = _controlAt(focus.context! as Element);
  final copies = find
      .byWidgetPredicate(
        (widget) => widget is Focus && widget.focusNode == focus,
      )
      .evaluate()
      .where((element) => element != known.element)
      .map(_controlAt)
      .toList();
  if (copies.isEmpty) {
    return known;
  }
  return [known, ...copies].firstWhere(
    (control) => receivesTap(tester, control, within: control.rect),
    orElse: () => known,
  );
}

FocusedControl _controlAt(Element element) {
  final object = element.findRenderObject()!;
  return (
    element: element,
    rect: MatrixUtils.transformRect(
      object.getTransformTo(null),
      object.semanticBounds,
    ),
  );
}

/// Whether [control] is hit by a tap on one of a grid of points of the part of
/// it inside [within].
bool receivesTap(
  WidgetTester tester,
  FocusedControl control, {
  required Rect within,
}) {
  final shown = control.rect.intersect(within);
  if (shown.width <= 0 || shown.height <= 0) {
    return false;
  }
  final target = control.element.findRenderObject()!;
  for (var x = 1; x < _gridSize; x++) {
    for (var y = 1; y < _gridSize; y++) {
      final point =
          shown.topLeft +
          Offset(shown.width * x / _gridSize, shown.height * y / _gridSize);
      final hit = tester.hitTestOnBinding(point);
      if (hit.path.any((entry) => entry.target == target)) {
        return true;
      }
    }
  }
  return false;
}

const _gridSize = 10;
