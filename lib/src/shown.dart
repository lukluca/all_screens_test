import 'package:all_screens_test/src/semantics_nodes.dart';
import 'package:all_screens_test/src/settle.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scrolls [element] to the start of the areas it scrolls in, then to their
/// middle, until [isShown] holds, and returns whether it did.
///
/// At the start, a bar over the page can cover it, and the centre of what is
/// taller than the window is out of it.
Future<bool> scrollUntilShown(
  WidgetTester tester,
  Element element,
  bool Function() isShown,
) async {
  for (final alignment in const [0.0, 0.5]) {
    if (!element.mounted) {
      return false;
    }
    await Scrollable.ensureVisible(element, alignment: alignment);
    await settle(tester);
    if (element.mounted && isShown()) {
      return true;
    }
  }
  return false;
}

/// Whether nothing that takes taps is over the centre of the part of [area]
/// that is in the window. [area] is in the coordinates of [box], a part of
/// [control].
///
/// The [control] may ignore taps itself, as in an [AbsorbPointer]: the tap then
/// goes to what is around it, and not to something beside it.
bool isUncovered(
  WidgetTester tester,
  RenderObject control,
  RenderBox box,
  Rect area,
) {
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final shown = MatrixUtils.transformRect(
    box.getTransformTo(null),
    area,
  ).intersect(window);
  if (shown.width <= 0 || shown.height <= 0) {
    return false;
  }
  final top = tester
      .hitTestOnBinding(shown.center)
      .path
      .map((entry) => entry.target)
      .whereType<RenderObject>()
      .firstOrNull;
  return top != null &&
      (withParents(top).contains(control) ||
          withParents(control).contains(top));
}

/// Whether a tap at the centre of [field] goes to a widget around it, with the
/// same size: a `GestureDetector` with the field in an [AbsorbPointer], such as
/// one that opens a date picker.
bool isTappedAround(WidgetTester tester, RenderBox field) {
  final around = withParents(field)
      .skip(1)
      // The listener of a scrolling area scrolls, and takes no tap.
      .takeWhile(
        (parent) =>
            parent is RenderBox &&
            parent is! RenderAbstractViewport &&
            parent.size == field.size,
      )
      .whereType<RenderPointerListener>()
      .toSet();
  final center = field.localToGlobal(field.size.center(Offset.zero));
  return tester
      .hitTestOnBinding(center)
      .path
      .any((entry) => around.contains(entry.target));
}
