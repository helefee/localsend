import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/pages/device_details_page.dart';
import 'package:localsend_app/pages/troubleshoot_page.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/system_date_time_formatter.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
import 'package:localsend_app/widget/chat/scan_button.dart';
import 'package:localsend_app/widget/dialogs/address_input_dialog.dart';
import 'package:localsend_app/widget/dialogs/favorite_dialog.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// The discovered devices, keyed by fingerprint.
/// Separate provider so the chat UI can be tested without the discovery.
final chatNearbyDevicesProvider = ViewProvider<Map<String, Device>>((ref) {
  return ref.watch(nearbyDevicesProvider.select((s) => s.allDevices));
});

/// The discovered device of the conversation [peerKey].
Device? findChatDevice(Map<String, Device> nearby, String peerKey) {
  return nearby.values.firstWhereOrNull((d) => peerKeyOf(fingerprint: d.fingerprint, ip: d.ip) == peerKey);
}

/// The title of a conversation: the alias of the peer, or the name of the imported old receive history.
String conversationTitle(String peerKey, String alias) => peerKey == legacyPeerKey ? t.chatPage.legacy.title : alias;

/// The icon of a conversation.
IconData conversationIcon(String peerKey, DeviceType deviceType) => peerKey == legacyPeerKey ? Icons.history : deviceType.icon;

/// All conversations, latest first, plus nearby devices without a conversation.
/// The nearby section also has the scan, the manual address and the favorites (formerly on the send tab).
class ChatListView extends StatelessWidget {
  /// The highlighted conversation (two-pane layout).
  final String? selectedPeerKey;

  /// Called when a conversation or a nearby device is tapped.
  /// [device] is set when a nearby device without conversation has been tapped.
  final void Function(String peerKey, Device? device) onOpen;

  /// Called after a conversation has been deleted.
  final void Function(String peerKey)? onDeleted;

  /// Shown on top of the list and scrolled with it (this device, the pending selection).
  final List<Widget> header;

  const ChatListView({
    required this.selectedPeerKey,
    required this.onOpen,
    this.onDeleted,
    this.header = const [],
    super.key,
  });

  Future<void> _openFromDialog(BuildContext context, Widget dialog) async {
    final device = await showDialog<Device?>(context: context, builder: (_) => dialog);
    if (device != null) {
      onOpen(peerKeyOf(fingerprint: device.fingerprint, ip: device.ip), device);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.ref.watch(conversationProvider);
    final conversations = chat.sortedConversations;
    final allNearby = context.ref.watch(chatNearbyDevicesProvider);
    final nearby = allNearby.values.where((d) {
      return !chat.conversations.containsKey(peerKeyOf(fingerprint: d.fingerprint, ip: d.ip));
    }).toList();

    return ListView(
      children: [
        ...header,
        if (conversations.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(t.chatPage.empty, textAlign: TextAlign.center),
          ),
        for (final conversation in conversations)
          _ConversationTile(
            conversation: conversation,
            lastMessage: chat.messagesOf(conversation.peerKey).lastOrNull,
            selected: conversation.peerKey == selectedPeerKey,
            nearby: findChatDevice(allNearby, conversation.peerKey) != null,
            onTap: () => onOpen(conversation.peerKey, null),
            onDeleted: onDeleted,
          ),
        Padding(
          key: const ValueKey('nearby-header'),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 0),
          child: Row(
            children: [
              Expanded(child: Text(t.chatPage.nearby, style: Theme.of(context).textTheme.titleSmall)),
              const ScanButton(),
              IconButton(
                tooltip: t.sendTab.manualSending,
                icon: const Icon(Icons.ads_click),
                onPressed: () async => await _openFromDialog(context, const AddressInputDialog()),
              ),
              IconButton(
                tooltip: t.dialogs.favoriteDialog.title,
                icon: const Icon(Icons.favorite_border),
                onPressed: () async => await _openFromDialog(context, const FavoritesDialog()),
              ),
            ],
          ),
        ),
        if (allNearby.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              t.chatPage.nearbyEmpty,
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        for (final device in nearby)
          ListTile(
            leading: _Avatar(icon: device.deviceType.icon, nearby: true),
            title: Text(device.alias),
            subtitle: device.deviceModel == null ? null : Text(device.deviceModel!),
            selected: peerKeyOf(fingerprint: device.fingerprint, ip: device.ip) == selectedPeerKey,
            onTap: () => onOpen(peerKeyOf(fingerprint: device.fingerprint, ip: device.ip), device),
            onLongPress: () async => await context.push(() => DeviceDetailsPage(device: device)),
          ),
        if (allNearby.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton(
                onPressed: () async => await context.push(() => const TroubleshootPage()),
                child: Text(t.troubleshootPage.title),
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// The device icon, with a green dot when the device is nearby (reachable).
class _Avatar extends StatelessWidget {
  final IconData icon;
  final bool nearby;

  const _Avatar({required this.icon, required this.nearby});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(child: Icon(icon)),
        if (nearby)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final ChatMessage? lastMessage;
  final bool selected;
  final bool nearby;
  final VoidCallback onTap;
  final void Function(String peerKey)? onDeleted;

  const _ConversationTile({
    required this.conversation,
    required this.lastMessage,
    required this.selected,
    required this.nearby,
    required this.onTap,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final last = lastMessage;
    return ListTile(
      selected: selected,
      leading: _Avatar(icon: conversationIcon(conversation.peerKey, conversation.deviceType), nearby: nearby),
      title: Text(conversationTitle(conversation.peerKey, conversation.alias), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: last == null ? null : Text(_preview(last), maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            SystemDateTimeFormatter.time(context, conversation.lastActivity.toLocal()),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (conversation.unreadCount > 0) Badge(label: Text('${conversation.unreadCount}')),
        ],
      ),
      onTap: onTap,
      onLongPress: () async {
        final delete = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.chatPage.deleteConversation),
            content: Text(t.chatPage.deleteConversationContent),
            actions: [
              TextButton(onPressed: () => context.pop(false), child: Text(t.general.cancel)),
              FilledButton(onPressed: () => context.pop(true), child: Text(t.general.delete)),
            ],
          ),
        );
        if (delete == true && context.mounted) {
          context.ref.redux(conversationProvider).dispatch(DeleteConversationAction(conversation.peerKey));
          onDeleted?.call(conversation.peerKey);
        }
      },
    );
  }
}

String _preview(ChatMessage message) {
  final content = switch (message.kind) {
    MessageKind.text => message.text ?? '',
    MessageKind.files =>
      message.attachments.length == 1 ? message.attachments.first.fileName : t.chatPage.fileCount(count: message.attachments.length),
  };
  final prefix = message.direction == MessageDirection.outgoing ? '↑ ' : '';
  final state = message.state == MessageState.done || message.kind == MessageKind.text ? '' : ' · ${message.state.label}';
  return '$prefix$content$state';
}
