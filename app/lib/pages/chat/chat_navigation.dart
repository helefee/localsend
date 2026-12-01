import 'package:flutter/widgets.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/pages/settings/settings_page.dart';
import 'package:localsend_app/pages/tabs/chats_tab.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// Shows the conversation [peerKey] on the chats tab:
/// phones push the conversation page, larger screens select it in the two-pane layout.
/// The caller is responsible for showing the chats tab.
void showConversation(Ref ref, {required String peerKey, Device? device}) {
  final navigator = Routerino.navigatorKey.currentState;
  if (navigator == null) {
    return;
  }
  final width = MediaQuery.sizeOf(navigator.context).width;
  if (SizingInformation(width).isMobile) {
    // ignore: discarded_futures
    Routerino.context.push(() => ChatThreadPage(peerKey: peerKey, device: device));
  } else {
    closeSettings(ref);
    ref.notifier(chatSelectionProvider).setState((_) => ChatSelection(peerKey: peerKey, device: device));
  }
}

void closeSettings(Ref ref) {
  ref.notifier(chatSettingsOpenProvider).setState((_) => false);
}

/// Opens settings: a new page on phones, the detail pane on larger screens.
/// On a large screen, calling this again closes settings (see also [closeSettings]).
void openSettings(Ref ref) {
  final navigator = Routerino.navigatorKey.currentState;
  final context = navigator?.context ?? Routerino.context;
  if (SizingInformation(MediaQuery.sizeOf(context).width).isMobile) {
    // ignore: discarded_futures
    Routerino.context.push(() => const SettingsPage());
  } else if (ref.read(chatSettingsOpenProvider)) {
    closeSettings(ref);
  } else {
    ref.notifier(chatSettingsOpenProvider).setState((_) => true);
  }
}
