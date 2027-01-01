import 'dart:async';

import 'package:all_screens_test/src/scroll_through.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finds the visible texts that are built, without icons.
final Finder visibleParagraphs = find.byElementPredicate(_isVisibleParagraph);

/// Finds the [visibleParagraphs], and the visible values of the text fields, a
/// `SelectableText` included.
final Finder visibleTexts = find.byElementPredicate(
  (element) =>
      _isVisibleParagraph(element) ||
      element is RenderObjectElement &&
          element.renderObject is RenderEditable &&
          !isHidden(element),
);

/// The text that [object] draws, if it is a paragraph or the value of a field.
InlineSpan? textOf(RenderObject? object) => switch (object) {
  RenderParagraph(:final text) => text,
  RenderEditable(:final text) => text,
  _ => null,
};

/// Calls [read] once on each of the [texts] of the open screen, such as
/// [visibleParagraphs] or [visibleTexts], scrolling through the page to reach
/// them all.
///
/// Each one is read where it is first found: on the screen as it opened, then
/// from the start of each scrolling area on. Returns whether the whole page was
/// read, as [scrollThrough] does.
Future<bool> readTexts(
  WidgetTester tester,
  Finder texts,
  FutureOr<void> Function(Element element) read,
) async {
  final elements = Set<Element>.identity();
  final places = <_Place>{};
  return await scrollThrough(tester, () async {
    for (final element in texts.evaluate().toList()) {
      // The place is only looked up for an element not seen yet.
      if (elements.add(element) && places.add(_Place(element))) {
        await read(element);
      }
    }
  });
}

/// Where a text is in the widget tree, and what it says.
///
/// A lazy list disposes a row that is scrolled away, and builds it again as
/// other objects: they have the same place, as the index of the row is in it.
@immutable
class _Place {
  _Place(Element element)
    : _text = textOf(element.renderObject)?.toPlainText() ?? '',
      _slots = _slotsOf(element);

  final String _text;

  /// The slot of the text in its parent, of that one in its own, and so on.
  final List<Object?> _slots;

  static List<Object?> _slotsOf(Element element) {
    final slots = [_slotOf(element)];
    element.visitAncestorElements((ancestor) {
      slots.add(_slotOf(ancestor));
      return true;
    });
    return slots;
  }

  /// An indexed slot also holds the element before, which can be rebuilt.
  static Object? _slotOf(Element element) => switch (element.slot) {
    IndexedSlot(:final index) => index,
    final slot => slot,
  };

  @override
  bool operator ==(Object other) =>
      other is _Place &&
      other._text == _text &&
      listEquals(other._slots, _slots);

  @override
  int get hashCode => Object.hash(_text, Object.hashAll(_slots));
}

bool _isVisibleParagraph(Element element) =>
    element is RenderObjectElement &&
    element.renderObject is RenderParagraph &&
    element.findAncestorWidgetOfExactType<Icon>() == null &&
    !isHidden(element);

/// Whether a parent keeps the room of [element] without drawing it, with an
/// opacity of 0 or with a `Visibility`.
///
/// What takes no room, such as the child of an `Offstage`, is not found at all.
bool isHidden(Element element) =>
    _renderObjectsFrom(element).any(_isTransparent) ||
    _isInHidingVisibility(element);

/// Whether [field] is hidden, or what it builds to type into is, so that the
/// user cannot type into it.
///
/// Unlike a text, a field with an opacity of 0 is in use as long as it takes
/// taps, such as one over the boxes that show the digits of a one-time code.
bool isHiddenField(Element field) => find
    .descendant(
      of: find.byElementPredicate((e) => e == field),
      matching: find.byType(EditableText),
      matchRoot: true,
    )
    .evaluate()
    .any(
      (editable) =>
          _isInHidingVisibility(editable) ||
          _renderObjectsFrom(editable).any(_isTransparent) &&
              _renderObjectsFrom(editable).any(_ignoresTaps),
    );

/// The render object of [element], then its parents.
Iterable<RenderObject> _renderObjectsFrom(Element element) sync* {
  for (var node = element.renderObject; node != null; node = node.parent) {
    yield node;
  }
}

/// Whether a `Visibility` that is not visible keeps the room of [element].
bool _isInHidingVisibility(Element element) {
  final parents = Set<RenderObject>.identity()
    ..addAll(_renderObjectsFrom(element));
  var hidden = false;
  element.visitAncestorElements((ancestor) {
    // The child of an `OverlayPortal` is drawn elsewhere: not by this parent.
    hidden =
        _hidesItsChild(ancestor.widget) &&
        parents.contains(ancestor.renderObject);
    return !hidden;
  });
  return hidden;
}

bool _isTransparent(RenderObject object) => switch (object) {
  RenderOpacity(:final opacity) => opacity == 0,
  RenderSliverOpacity(:final opacity) => opacity == 0,
  RenderAnimatedOpacityMixin(:final opacity) => opacity.value == 0,
  _ => false,
};

/// Whether [object] keeps the taps from what is inside it.
bool _ignoresTaps(RenderObject object) => switch (object) {
  RenderIgnorePointer(:final ignoring) => ignoring,
  RenderSliverIgnorePointer(:final ignoring) => ignoring,
  RenderAbsorbPointer(:final absorbing) => absorbing,
  _ => false,
};

/// Without `maintainSize` the child is offstage, or the replacement is shown.
bool _hidesItsChild(Widget widget) => switch (widget) {
  Visibility(:final visible, :final maintainSize) => !visible && maintainSize,
  SliverVisibility(:final visible, :final maintainSize) =>
    !visible && maintainSize,
  _ => false,
};
