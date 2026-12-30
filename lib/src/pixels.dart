import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// RGBA pixels, row by row, and how many there are in a row.
typedef Picture = ({ByteData pixels, int width});

/// The pixels drawn in [area] of the window, in logical pixels, or `null`
/// when it is all outside the window.
///
/// A logical pixel is drawn with [zoom] pixels.
Future<Picture?> drawnPixels(
  WidgetTester tester,
  Rect area, {
  required double zoom,
}) async {
  final view = tester.binding.renderViews.firstWhere(
    (view) => view.flutterView == tester.view,
  );
  final pixelRatio = tester.view.devicePixelRatio;
  final physical = Rect.fromLTRB(
    area.left * pixelRatio,
    area.top * pixelRatio,
    area.right * pixelRatio,
    area.bottom * pixelRatio,
  ).intersect(Offset.zero & tester.view.physicalSize);
  if (physical.isEmpty) {
    return null;
  }
  // The tests have no other access to the pixels of the window.
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  return await tester.binding.runAsync(() async {
    final image = await layer.toImage(physical, pixelRatio: zoom / pixelRatio);
    final width = image.width;
    final data = await image.toByteData();
    image.dispose();
    return (pixels: data!, width: width);
  });
}
