import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:test/test.dart';

void main() {
  // Regression: the home page dispatches this before [postInit] (which starts the server and the discovery).
  // It used to jump a page controller without any attached [PageView], which threw and aborted the start:
  // the device was neither reachable nor discoverable.
  test('changing the tab works without any attached page view', () {
    final ref = RefenaContainer();
    expect(() => ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.chats)), returnsNormally);
    expect(ref.read(homePageControllerProvider).currentTab, HomeTab.chats);

    ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(HomeTab.settings));
    expect(ref.read(homePageControllerProvider).currentTab, HomeTab.settings);
  });
}
