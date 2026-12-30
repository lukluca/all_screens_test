import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A window the app must work in; `size` is in logical pixels.
typedef TestViewport = ({String name, Size size, double pixelRatio});

/// Phone portrait.
const TestViewport phonePortrait = (
  name: 'phone portrait',
  size: Size(390, 844),
  pixelRatio: 3,
);

/// A desktop-sized window.
const TestViewport desktopWindow = (
  name: 'desktop window',
  size: Size(1440, 900),
  pixelRatio: 1,
);

/// From a small landscape phone to a large desktop window.
const List<TestViewport> allViewports = [
  phonePortrait,
  (name: 'phone landscape', size: Size(844, 390), pixelRatio: 3),
  (name: 'small phone landscape', size: Size(667, 375), pixelRatio: 2),
  (name: 'tablet portrait', size: Size(768, 1024), pixelRatio: 2),
  (name: 'tablet landscape', size: Size(1194, 834), pixelRatio: 2),
  desktopWindow,
  (name: 'large desktop window', size: Size(1920, 1080), pixelRatio: 1),
];

/// The phones where large text has the least room.
const List<TestViewport> largeTextViewports = [
  (name: 'small phone portrait', size: Size(360, 640), pixelRatio: 3),
  (name: 'phone landscape', size: Size(844, 390), pixelRatio: 3),
  (name: 'small phone landscape', size: Size(640, 360), pixelRatio: 2),
  (name: 'smallest phone landscape', size: Size(568, 320), pixelRatio: 2),
];

/// The phones where an on-screen keyboard leaves the least room, and phone
/// portrait.
const List<TestViewport> softKeyboardViewports = [
  phonePortrait,
  (name: 'phone landscape', size: Size(844, 390), pixelRatio: 3),
  (name: 'small phone landscape', size: Size(640, 360), pixelRatio: 2),
  (name: 'smallest phone landscape', size: Size(568, 320), pixelRatio: 2),
];

/// The narrow phones where a long text is cut first.
const List<TestViewport> truncatedTextViewports = [
  (name: 'smallest phone portrait', size: Size(320, 568), pixelRatio: 2),
  phonePortrait,
];

/// Resizes [tester]'s window to [viewport] for the current test.
void setViewport(WidgetTester tester, TestViewport viewport) {
  tester.view.physicalSize = viewport.size * viewport.pixelRatio;
  tester.view.devicePixelRatio = viewport.pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Sets the system text scale to [scale] for the current test.
void setTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
