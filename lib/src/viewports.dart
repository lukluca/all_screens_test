import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A window the app must work in; `size` is in logical pixels.
typedef TestViewport = ({String name, Size size, double pixelRatio});

/// The narrowest phone, 320 wide as WCAG 1.4.10 Reflow asks for.
const TestViewport smallestPhonePortrait = (
  name: 'smallest phone portrait',
  size: Size(320, 568),
  pixelRatio: 2,
);

/// [smallestPhonePortrait] on its side.
const TestViewport smallestPhoneLandscape = (
  name: 'smallest phone landscape',
  size: Size(568, 320),
  pixelRatio: 2,
);

/// A small phone, portrait.
const TestViewport smallPhonePortrait = (
  name: 'small phone portrait',
  size: Size(360, 640),
  pixelRatio: 3,
);

/// [smallPhonePortrait] on its side.
const TestViewport smallPhoneLandscape = (
  name: 'small phone landscape',
  size: Size(640, 360),
  pixelRatio: 2,
);

/// A phone between the small one and [phoneLandscape], landscape.
const TestViewport mediumPhoneLandscape = (
  name: 'medium phone landscape',
  size: Size(667, 375),
  pixelRatio: 2,
);

/// Phone portrait.
const TestViewport phonePortrait = (
  name: 'phone portrait',
  size: Size(390, 844),
  pixelRatio: 3,
);

/// [phonePortrait] on its side.
const TestViewport phoneLandscape = (
  name: 'phone landscape',
  size: Size(844, 390),
  pixelRatio: 3,
);

/// Tablet portrait.
const TestViewport tabletPortrait = (
  name: 'tablet portrait',
  size: Size(768, 1024),
  pixelRatio: 2,
);

/// Tablet landscape.
const TestViewport tabletLandscape = (
  name: 'tablet landscape',
  size: Size(1194, 834),
  pixelRatio: 2,
);

/// A desktop-sized window.
const TestViewport desktopWindow = (
  name: 'desktop window',
  size: Size(1440, 900),
  pixelRatio: 1,
);

/// A large desktop window.
const TestViewport largeDesktopWindow = (
  name: 'large desktop window',
  size: Size(1920, 1080),
  pixelRatio: 1,
);

/// From the narrowest phone to a large desktop window.
const List<TestViewport> allViewports = [
  smallestPhonePortrait,
  phonePortrait,
  phoneLandscape,
  mediumPhoneLandscape,
  tabletPortrait,
  tabletLandscape,
  desktopWindow,
  largeDesktopWindow,
];

/// The phones where large text has the least room.
const List<TestViewport> largeTextViewports = [
  smallestPhonePortrait,
  smallPhonePortrait,
  phoneLandscape,
  smallPhoneLandscape,
  smallestPhoneLandscape,
];

/// The phones where an on-screen keyboard leaves the least room, and phone
/// portrait.
const List<TestViewport> softKeyboardViewports = [
  phonePortrait,
  phoneLandscape,
  smallPhoneLandscape,
  smallestPhoneLandscape,
];

/// The narrow phones where a long text is cut first.
const List<TestViewport> truncatedTextViewports = [
  smallestPhonePortrait,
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
