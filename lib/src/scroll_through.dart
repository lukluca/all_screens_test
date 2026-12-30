import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs [check] on the open screen as it is, then at each position of each
/// scrolling area in the window, those inside another one included.
///
/// Areas are scrolled by half their length at a time, so what is shorter than
/// that is whole in at least one position. An area the user cannot scroll
/// stays as it is. Every area is put back where it was.
///
/// Returns whether every area was followed from its start to its end: not so
/// for a list that is too long, or for an area removed on the way.
Future<bool> scrollThrough(
  WidgetTester tester,
  Future<void> Function() check,
) async {
  await check();
  return (await _scrollAreasOf(tester, null, check)).whole;
}

/// Scrolls through the page as [scrollThrough] does until [finder] matches,
/// stops there, and returns whether it did. It does not scroll when there is a
/// match already. With no match, every area is put back where it was.
///
/// A lazy list, such as a `ListView`, builds only what is near the window: this
/// builds the rest of it.
Future<bool> scrollUntilFound(WidgetTester tester, Finder finder) async {
  bool found() => finder.evaluate().isNotEmpty;
  if (!found()) {
    await _scrollAreasOf(tester, null, () async {}, until: found);
  }
  return found();
}

bool _never() => false;

/// Runs [action], which may scroll the areas around [context], and puts them
/// back where they were.
Future<void> keepingScroll(
  WidgetTester tester,
  BuildContext context,
  Future<void> Function() action,
) async {
  final opened = [
    for (final area in _areasAround(context)) (area, area.position.pixels),
  ];
  await action();
  for (final (area, offset) in opened) {
    if (area.mounted) {
      await _scrollTo(tester, area, offset);
    }
  }
}

/// How far an area is followed on each side of where it opens, in lengths of
/// the area: a list can be endless.
const _maxLengths = 50;

/// Scrolls the outermost areas inside [parent], or on the whole screen, and
/// returns whether there is any, and whether each was followed from its start
/// to its end. Once [until] holds, it stops and leaves them where they are.
Future<({bool any, bool whole})> _scrollAreasOf(
  WidgetTester tester,
  ScrollableState? parent,
  Future<void> Function() check, {
  bool Function() until = _never,
}) async {
  final areas = _areasOf(tester, parent);
  var whole = true;
  for (final area in areas) {
    if (until()) {
      whole = false;
      break;
    }
    if (!area.mounted || !await _scrollArea(tester, area, check, until)) {
      whole = false;
    }
  }
  return (any: areas.isNotEmpty, whole: whole);
}

/// Scrolls [area], and returns whether it was followed from its start to its
/// end, as were the areas inside it.
Future<bool> _scrollArea(
  WidgetTester tester,
  ScrollableState area,
  Future<void> Function() check,
  bool Function() until,
) async {
  final opened = area.position.pixels;
  final reach = area.position.viewportDimension * _maxLengths;
  final step = _stepOf(area.position);

  var offset = max(area.position.minScrollExtent, opened - reach);
  var whole = offset <= area.position.minScrollExtent;
  while (area.mounted) {
    await _scrollTo(tester, area, offset);
    final inside = await _scrollAreasOf(tester, area, check, until: until);
    whole = whole && inside.whole;
    if (!inside.any) {
      await check();
    }
    if (!area.mounted || until()) {
      return false;
    }
    // Read again each time: a lazy list only estimates where it ends.
    final end = min(area.position.maxScrollExtent, opened + reach);
    if (offset >= end) {
      whole = whole && end >= area.position.maxScrollExtent;
      break;
    }
    offset = min(offset + step, end);
  }
  if (!area.mounted) {
    return false;
  }
  await _scrollTo(tester, area, opened);
  return whole;
}

/// A page view rests on whole pages only.
double _stepOf(ScrollPosition position) => position is PageMetrics
    ? position.viewportDimension * (position as PageMetrics).viewportFraction
    : position.viewportDimension / 2;

Future<void> _scrollTo(
  WidgetTester tester,
  ScrollableState area,
  double offset,
) async {
  if (area.position.pixels == offset) {
    return;
  }
  area.position.jumpTo(offset);
  // Not pumpAndSettle: a progress indicator further down never settles.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// The areas in the window that the user can scroll, inside [parent] and in no
/// other such area between the two.
List<ScrollableState> _areasOf(WidgetTester tester, ScrollableState? parent) {
  final all = find.byType(Scrollable);
  final inside = parent == null
      ? all
      : find.descendant(
          of: find.byElementPredicate((e) => e == parent.context),
          matching: all,
        );
  final areas = {
    for (final element in inside.evaluate())
      if ((element as StatefulElement).state case final ScrollableState state
          when _canScroll(tester, state))
        state,
  };
  return [
    for (final area in areas)
      if (!_areasAround(
        area.context,
      ).takeWhile((ancestor) => ancestor != parent).any(areas.contains))
        area,
  ];
}

bool _canScroll(WidgetTester tester, ScrollableState area) {
  final position = area.position;
  final box = area.context.findRenderObject();
  if (!position.hasContentDimensions ||
      position.viewportDimension <= 0 ||
      position.minScrollExtent >= position.maxScrollExtent ||
      !position.physics.shouldAcceptUserOffset(position) ||
      box is! RenderBox) {
    return false;
  }
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final shown = MatrixUtils.transformRect(
    box.getTransformTo(null),
    box.paintBounds,
  ).intersect(window);
  return shown.width > 0 && shown.height > 0;
}

/// The areas [context] is in, innermost first.
Iterable<ScrollableState> _areasAround(BuildContext context) sync* {
  var ancestor = context.findAncestorStateOfType<ScrollableState>();
  while (ancestor != null) {
    yield ancestor;
    ancestor = ancestor.context.findAncestorStateOfType<ScrollableState>();
  }
}
