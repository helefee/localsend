import 'package:localsend_app/pages/home_page.dart';
import 'package:refena_flutter/refena_flutter.dart';

class HomePageVm {
  final HomeTab currentTab;
  final void Function(HomeTab) changeTab;

  HomePageVm({
    required this.currentTab,
    required this.changeTab,
  });
}

final homePageControllerProvider = ReduxProvider<HomePageController, HomePageVm>(
  (ref) => HomePageController(),
);

class HomePageController extends ReduxNotifier<HomePageVm> {
  @override
  HomePageVm init() {
    return HomePageVm(
      currentTab: HomeTab.chats,
      changeTab: (tab) => redux.dispatch(ChangeTabAction(tab)),
    );
  }
}

/// Changes the current tab.
/// The home page has no [PageView] anymore (the chats replace the receive and send tabs),
/// so this must not touch a page controller: one without clients throws,
/// which used to abort the start of the app before the server and the discovery were started.
class ChangeTabAction extends ReduxAction<HomePageController, HomePageVm> {
  final HomeTab tab;

  ChangeTabAction(this.tab);

  @override
  HomePageVm reduce() {
    return HomePageVm(
      currentTab: tab,
      changeTab: state.changeTab,
    );
  }
}
