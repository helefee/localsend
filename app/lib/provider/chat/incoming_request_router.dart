import 'package:flutter/widgets.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/state/server/receive_session_state.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/home_page_controller.dart';
import 'package:localsend_app/pages/tabs/chats_tab.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:logging/logging.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

final _logger = Logger('IncomingRequestRouter');

/// Whether an incoming file request should be answered in the chat
/// instead of the full-screen [ReceivePage].
///
/// The chat is only used when the user can see it:
/// - the conversation with the sender is open, or
/// - the chats tab is shown without any page on top of it.
///
/// Otherwise (app in background, another page or conversation open,
/// anonymous browser upload) the [ReceivePage] is used as before.
bool shouldHandleRequestInChat({
  required bool appInForeground,
  required bool anonymousSender,
  required bool webUpload,
  required HomeTab currentTab,
  required bool atRootRoute,
  required String? openPeerKey,
  required String peerKey,
}) {
  if (!appInForeground || anonymousSender || webUpload) {
    return false;
  }
  if (openPeerKey == peerKey) {
    return true;
  }
  return atRootRoute && currentTab == HomeTab.chats;
}

/// Decides how to show the request of [session] and opens the conversation with the sender if the chat is used.
/// Returns true if the request is handled in the chat.
bool tryHandleRequestInChat(Ref ref, ReceiveSessionState session, {required bool webUpload}) {
  try {
    final peerKey = peerKeyOf(fingerprint: session.sender.fingerprint, ip: session.sender.ip);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final navigator = Routerino.navigatorKey.currentState;
    final openPeerKey = ref.read(conversationProvider).openPeerKey;

    final handle = shouldHandleRequestInChat(
      // Desktop windows have been brought to the front before.
      appInForeground: checkPlatformIsDesktop() || lifecycle == null || lifecycle == AppLifecycleState.resumed,
      anonymousSender: session.sender.fingerprint.isEmpty,
      webUpload: webUpload,
      currentTab: ref.read(homePageControllerProvider).currentTab,
      atRootRoute: navigator != null && !navigator.canPop(),
      openPeerKey: openPeerKey,
      peerKey: peerKey,
    );
    if (!handle || navigator == null) {
      return false;
    }

    if (openPeerKey != peerKey) {
      final width = MediaQuery.sizeOf(navigator.context).width;
      if (SizingInformation(width).isMobile) {
        // ignore: discarded_futures
        Routerino.context.push(() => ChatThreadPage(peerKey: peerKey, device: session.sender));
      } else {
        ref.notifier(chatSelectionProvider).setState((_) => ChatSelection(peerKey: peerKey, device: session.sender));
      }
    }
    return true;
  } catch (e, st) {
    _logger.warning('Could not show the request in the chat', e, st);
    return false;
  }
}
