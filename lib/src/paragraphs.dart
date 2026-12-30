import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The visible texts under [scope], or on the whole screen, without icons.
List<RenderParagraph> visibleParagraphs({Finder? scope}) {
  final paragraphs = find.byElementPredicate(
    (element) =>
        element is RenderObjectElement &&
        element.renderObject is RenderParagraph &&
        element.findAncestorWidgetOfExactType<Icon>() == null &&
        !_isTransparent(element.renderObject),
  );
  final found = scope == null
      ? paragraphs
      : find.descendant(of: scope, matching: paragraphs);
  return [
    for (final element in found.evaluate())
      element.renderObject! as RenderParagraph,
  ];
}

bool _isTransparent(RenderObject object) {
  for (RenderObject? node = object; node != null; node = node.parent) {
    if (node is RenderOpacity && node.opacity == 0 ||
        node is RenderAnimatedOpacity && node.opacity.value == 0) {
      return true;
    }
  }
  return false;
}
