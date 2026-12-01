import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/pages/receive_history_page.dart';
import 'package:localsend_app/pages/settings/settings_page.dart';
import 'package:localsend_app/pages/troubleshoot_page.dart';
import 'package:localsend_app/pages/web_share_page.dart';
import 'package:localsend_app/widget/chat/chat_list_toolbar.dart';
import 'package:localsend_app/widget/chat/my_device_tile.dart';
import 'package:localsend_app/widget/chat/pending_selection_bar.dart';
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

/// Whether settings is shown in the detail pane of the two-pane layout.
/// A conversation can stay selected, so closing settings returns to it.
final chatSettingsOpenProvider = StateProvider<bool>((ref) => false);

/// Width of the conversation list in the two-pane layout.
const chatListPaneWidth = 320.0;

/// The home tab: this device, the pending selection, the conversations and the nearby devices.
/// It replaces the former receive and send tabs.
/// Phones (< 700 px) open a conversation or settings as a new page,
/// larger screens show the list and the selected conversation (or settings) side by side.
/// The chat list has a bottom toolbar (settings, scan, address, favorites) on every size.
class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Watched outside of the builder callback, so Refena tracks it for this widget.
    final selection = context.ref.watch(chatSelectionProvider);
    final settingsOpen = context.ref.watch(chatSettingsOpenProvider);
    return ResponsiveBuilder(
      builder: (sizingInformation) {
        if (sizingInformation.isMobile) {
          return Scaffold(
            appBar: AppBar(title: Text(t.chatPage.title), actions: const [_HomeMenu()]),
            body: ChatListView(
              header: _header(),
              selectedPeerKey: null,
              onOpen: (peerKey, device) async {
                await context.push(() => ChatThreadPage(peerKey: peerKey, device: device));
              },
            ),
            bottomNavigationBar: ChatListToolbar(
              settingsSelected: false,
              onSettings: () async => await context.push(() => const SettingsPage()),
              onOpenDevice: (peerKey, device) async {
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
                appBar: AppBar(title: Text(t.chatPage.title), actions: const [_HomeMenu()]),
                body: ChatListView(
                  header: _header(),
                  selectedPeerKey: settingsOpen ? null : selection?.peerKey,
                  onOpen: (peerKey, device) {
                    context.ref.notifier(chatSettingsOpenProvider).setState((_) => false);
                    context.ref.notifier(chatSelectionProvider).setState((_) => ChatSelection(peerKey: peerKey, device: device));
                  },
                  onDeleted: (peerKey) {
                    if (context.ref.read(chatSelectionProvider)?.peerKey == peerKey) {
                      context.ref.notifier(chatSelectionProvider).setState((_) => null);
                    }
                  },
                ),
                bottomNavigationBar: ChatListToolbar(
                  settingsSelected: settingsOpen,
                  onSettings: () => context.ref.notifier(chatSettingsOpenProvider).setState((open) => !open),
                  onOpenDevice: (peerKey, device) {
                    context.ref.notifier(chatSettingsOpenProvider).setState((_) => false);
                    context.ref.notifier(chatSelectionProvider).setState((_) => ChatSelection(peerKey: peerKey, device: device));
                  },
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: settingsOpen
                  ? ChatSettingsPane(onClose: () => context.ref.notifier(chatSettingsOpenProvider).setState((_) => false))
                  : selection == null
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

/// This device (formerly the receive tab) and the pending selection.
List<Widget> _header() => [
  const MyDeviceTile(),
  PendingSelectionBar(
    actionLabel: t.chatPage.pending.chooseDevice,
    actionIcon: Icons.send,
    onAction: (context) async => await showSendTargets(context.ref),
  ),
  const Divider(height: 1),
];

enum _HomeMenuItem { send, receiveViaLink, history, troubleshoot }

/// Less frequent actions of the former tabs.
class _HomeMenu extends StatelessWidget {
  const _HomeMenu();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_HomeMenuItem>(
      tooltip: t.chatPage.me.menu,
      onSelected: (item) async {
        switch (item) {
          case _HomeMenuItem.send:
            await showSendTargets(context.ref);
          case _HomeMenuItem.receiveViaLink:
            await context.push(() => const WebSharePage());
          case _HomeMenuItem.history:
            await context.push(() => const ReceiveHistoryPage());
          case _HomeMenuItem.troubleshoot:
            await context.push(() => const TroubleshootPage());
        }
      },
      itemBuilder: (_) => [
        _item(_HomeMenuItem.send, Icons.send, t.chatPage.share.title),
        _item(_HomeMenuItem.receiveViaLink, Icons.language, t.chatPage.me.receiveViaLink),
        _item(_HomeMenuItem.history, Icons.history, t.receiveHistoryPage.title),
        _item(_HomeMenuItem.troubleshoot, Icons.build_outlined, t.troubleshootPage.title),
      ],
    );
  }

  PopupMenuItem<_HomeMenuItem> _item(_HomeMenuItem value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon), const SizedBox(width: 12), Text(label)],
      ),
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
