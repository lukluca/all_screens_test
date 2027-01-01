import 'dart:ui' show Tristate;

import 'package:all_screens_test/src/each_screen.dart';
import 'package:all_screens_test/src/screen_case.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/semantics_nodes.dart';
import 'package:all_screens_test/src/viewports.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers a test per screen and window: every control that can be tapped can
/// take keyboard focus too (WCAG 2.1.1 Keyboard).
///
/// It finds the controls that `testKeyboardNavigation` cannot know of: those
/// that are neither declared as focus stops nor reached by Tab, such as a
/// [GestureDetector] with an `onTap`.
///
/// The controls of [mayBeTapOnly] are left out: see [expectNoTapOnlyControl].
void testTapOnlyControls(
  List<ScreenCase> screens, {
  List<Finder Function()> mayBeTapOnly = const [],
  List<TestViewport> viewports = const [phonePortrait, desktopWindow],
}) => testEachScreen(
  screens,
  'has no control that works with a tap only',
  viewports: viewports,
  check: (tester, _) => expectNoTapOnlyControl(
    tester,
    mayBeTapOnly: [for (final finder in mayBeTapOnly) finder()],
  ),
);

/// Expects every control that can be tapped to be able to take keyboard focus,
/// scrolling through the page to reach them all.
///
/// [mayBeTapOnly] finds the exceptions, such as a tap that repeats what another
/// control does. Each finder leaves out the control that a matched widget is,
/// is the label of, or contains. A control inside one left out is still
/// reported: a tap on the whole page, which closes the keyboard, can be left
/// out alone.
///
/// These are not reported:
/// - links, such as a part of a text with a recognizer;
/// - the barrier of a modal or of a drawer, whose tap closes it;
/// - what only a screen reader can tap, such as the drag handle of a Material
///   bottom sheet.
Future<void> expectNoTapOnlyControl(
  WidgetTester tester, {
  List<Finder> mayBeTapOnly = const [],
}) => scrollThrough(
  tester,
  () async => expect(
    _tapOnlyControls(tester, mayBeTapOnly),
    isEmpty,
    reason:
        'controls that can be tapped but cannot take keyboard focus '
        '(WCAG 2.1.1)',
  ),
);

/// The controls in the window that can only be tapped, described.
List<String> _tapOnlyControls(WidgetTester tester, List<Finder> exceptions) {
  final found = <String>[];
  final excepted = {
    for (final finder in exceptions)
      for (final element in finder.evaluate()) ?element.findRenderObject(),
  };
  final focusable = _focusableNodes();
  for (final view in tester.binding.renderViews) {
    final owners = semanticsOwners(view);
    final labelled = excepted.map(_nodeOf).toSet();

    void visit(SemanticsNode node) {
      node.visitChildren((child) {
        visit(child);
        return true;
      });
      if (!_isTapOnly(node, focusable) || labelled.contains(node)) {
        return;
      }
      if (owners[node] case final owner?
          when _isBarrier(owner) ||
              !_takesPointer(owner) ||
              _withParents(owner)
                  .where(excepted.contains)
                  .any(
                    (match) => _isOutermost(node, match, owners, focusable),
                  )) {
        return;
      }
      found.add(_describe(node, view.flutterView.devicePixelRatio));
    }

    visit(view.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  return found;
}

/// The semantics nodes with a [FocusNode] that can take focus.
///
/// The flag of a semantics node is not enough: a [Focus] sets it before it
/// knows of an [ExcludeFocus] around it.
Set<SemanticsNode> _focusableNodes() {
  final attached = {
    for (final focus in FocusManager.instance.rootScope.descendants)
      focus.context: focus,
  };
  final nodes = <SemanticsNode>{};
  // A widget can build a control twice with one [FocusNode], which then knows
  // only one of the two: each [Focus] is read, and not only the nodes.
  for (final element in find.bySubtype<Focus>().evaluate()) {
    final widget = element.widget as Focus;
    final focus = widget.focusNode ?? attached[element];
    final object = element.findRenderObject();
    if (object == null ||
        focus == null ||
        focus is FocusScopeNode ||
        !focus.canRequestFocus) {
      continue;
    }
    nodes.addAll([
      ?_nodeOf(object),
      // The semantics can be declared by a widget inside instead.
      if (!widget.includeSemantics) ?_onlyNodeIn(object),
    ]);
  }
  return nodes;
}

/// The outermost semantics node inside [object], if it is only one.
SemanticsNode? _onlyNodeIn(RenderObject object) {
  final nodes = <SemanticsNode>[];
  void visit(RenderObject at) {
    if (at.debugSemantics case final node?) {
      nodes.add(node);
    } else {
      at.visitChildren(visit);
    }
  }

  visit(object);
  return nodes.length == 1 ? nodes.single : null;
}

bool _isTapOnly(SemanticsNode node, Set<SemanticsNode> focusable) {
  if (node.isMergedIntoParent || node.isInvisible) {
    return false;
  }
  final data = node.getSemanticsData();
  final flags = data.flagsCollection;
  return data.hasAction(SemanticsAction.tap) &&
      (flags.isFocused == Tristate.none || !focusable.contains(node)) &&
      !flags.isHidden &&
      !flags.isLink;
}

/// Whether no other control that can only be tapped is around [node], inside
/// [match].
bool _isOutermost(
  SemanticsNode node,
  RenderObject match,
  Map<SemanticsNode, RenderObject> owners,
  Set<SemanticsNode> focusable,
) {
  for (var at = node.parent; at != null; at = at.parent) {
    final owner = owners[at];
    if (_isTapOnly(at, focusable) &&
        owner != null &&
        _withParents(owner).contains(match)) {
      return false;
    }
  }
  return true;
}

String _describe(SemanticsNode node, double pixelRatio) {
  final data = node.getSemanticsData();
  final name = [
    data.label,
    data.tooltip,
  ].firstWhere((text) => text.isNotEmpty, orElse: () => 'no name');
  final rect = rectInWindow(node);
  final at = rect.topLeft / pixelRatio;
  final size = rect.size / pixelRatio;
  return '"$name", ${size.width.round()}x${size.height.round()} '
      'at (${at.dx.round()}, ${at.dy.round()})';
}

/// The semantics node that [object] is a part of.
SemanticsNode? _nodeOf(RenderObject object) {
  for (final at in _withParents(object)) {
    if (at.debugSemantics case var node?) {
      while (node.isMergedIntoParent && node.parent != null) {
        node = node.parent!;
      }
      return node;
    }
  }
  return null;
}

/// Whether [object] is the barrier of a modal, such as a [ModalBarrier], or of
/// an open drawer: a [BlockSemantics] as large as the area to tap.
bool _isBarrier(RenderObject object) => _sameArea(
  object,
).any((other) => other is RenderBlockSemantics && other.blocking);

/// Whether something in the area of [object] listens to the pointer. If not,
/// only a screen reader can tap it.
bool _takesPointer(RenderObject object) =>
    _sameArea(object).any((other) => other is RenderPointerListener) ||
    _hasListener(object);

bool _hasListener(RenderObject object) {
  var found = object is RenderPointerListener;
  object.visitChildren((child) => found = found || _hasListener(child));
  return found;
}

Iterable<RenderObject> _withParents(RenderObject object) sync* {
  for (RenderObject? at = object; at != null; at = at.parent) {
    yield at;
  }
}

/// [object], with the parents and the only children around it that have its
/// size.
Iterable<RenderObject> _sameArea(RenderObject object) sync* {
  bool isSame(RenderObject other) =>
      other is RenderBox && object is RenderBox && other.size == object.size;

  yield* _withParents(object).takeWhile(isSame);
  RenderObject? at = object;
  while (at != null) {
    final children = <RenderObject>[];
    at.visitChildren(children.add);
    at = children.length == 1 && isSame(children.single)
        ? children.single
        : null;
    if (at != null) {
      yield at;
    }
  }
}
