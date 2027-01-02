import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays the screen out on a tall surface so that lazily built or scrolled-away
/// controls exist and can be tapped in flow tests.
void useTallView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 2400);
  addTearDown(tester.view.reset);
}
