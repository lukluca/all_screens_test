import 'dart:async';

import 'package:all_screens_test/src/scroll_through.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finds every text that is built, icons included.
final Finder allParagraphs = find.byElementPredicate(
  (element) =>
      element is RenderObjectElement && element.renderObject is RenderParagraph,
);

/// Finds the visible texts that are built, without icons.
final Finder visibleParagraphs = find.byElementPredicate(_isVisibleParagraph);

/// Finds the [visibleParagraphs], and the visible values of the text fields, a
/// `SelectableText` included.
final Finder visibleTexts = find.byElementPredicate(
  (element) =>
      _isVisibleParagraph(element) ||
      element is RenderObjectElement &&
          element.renderObject is RenderEditable &&
          !_isTransparent(element.renderObject),
);

/// The text that [object] draws, if it is a paragraph or the value of a field.
InlineSpan? textOf(RenderObject? object) => switch (object) {
  RenderParagraph(:final text) => text,
  RenderEditable(:final text) => text,
  _ => null,
};

/// Calls [read] once on each of the [texts] of the open screen, such as
/// [allParagraphs] or [visibleTexts], scrolling through the page to reach them
/// all.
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
    !_isTransparent(element.renderObject);

bool _isTransparent(RenderObject object) {
  for (RenderObject? node = object; node != null; node = node.parent) {
    if (node is RenderOpacity && node.opacity == 0 ||
        node is RenderAnimatedOpacity && node.opacity.value == 0) {
      return true;
    }
  }
  return false;
}
