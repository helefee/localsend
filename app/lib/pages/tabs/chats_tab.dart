import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/widget/responsive_builder.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// The conversation shown in the detail pane of the two-pane layout.
class ChatSelection {
  final String peerKey;

  /// Set when a nearby device without conversation has been selected.
  final Device? device;

  const ChatSelection({required this.peerKey, required this.device});
}

/// Kept outside of the tab, so the selection survives switching tabs.
final chatSelectionProvider = StateProvider<ChatSelection?>((ref) => null);

/// Width of the conversation list in the two-pane layout.
const chatListPaneWidth = 320.0;

/// The home tab: the conversation list.
/// Phones (< 700 px) open a conversation as a new page,
/// larger screens show the list and the selected conversation side by side.
class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Watched outside of the builder callback, so Refena tracks it for this widget.
    final selection = context.ref.watch(chatSelectionProvider);
    return ResponsiveBuilder(
      builder: (sizingInformation) {
        if (sizingInformation.isMobile) {
          return Scaffold(
            appBar: AppBar(title: Text(t.chatPage.title)),
            body: ChatListView(
              selectedPeerKey: null,
              onOpen: (peerKey, device) async {
                await context.push(() => ChatThreadPage(peerKey: peerKey, device: device));
              },
            ),
          );
        }

        return Row(
          children: [
            SizedBox(
              width: chatListPaneWidth,
              child: Scaffold(
                appBar: AppBar(title: Text(t.chatPage.title)),
                body: ChatListView(
                  selectedPeerKey: selection?.peerKey,
                  onOpen: (peerKey, device) {
                    context.ref.notifier(chatSelectionProvider).setState((_) => ChatSelection(peerKey: peerKey, device: device));
                  },
                  onDeleted: (peerKey) {
                    if (context.ref.read(chatSelectionProvider)?.peerKey == peerKey) {
                      context.ref.notifier(chatSelectionProvider).setState((_) => null);
                    }
                  },
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: selection == null
                  ? const _NoSelection()
                  : ChatThreadPage(
                      // A new state per conversation (text field, read marker).
                      key: ValueKey(selection.peerKey),
                      peerKey: selection.peerKey,
                      device: selection.device,
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _NoSelection extends StatelessWidget {
  const _NoSelection();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.forum_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 16),
          Text(t.chatPage.selectConversation, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
