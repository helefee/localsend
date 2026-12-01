import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/system_date_time_formatter.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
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
class ChatListView extends StatelessWidget {
  /// The highlighted conversation (two-pane layout).
  final String? selectedPeerKey;

  /// Called when a conversation or a nearby device is tapped.
  /// [device] is set when a nearby device without conversation has been tapped.
  final void Function(String peerKey, Device? device) onOpen;

  /// Called after a conversation has been deleted.
  final void Function(String peerKey)? onDeleted;

  const ChatListView({
    required this.selectedPeerKey,
    required this.onOpen,
    this.onDeleted,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final chat = context.ref.watch(conversationProvider);
    final conversations = chat.sortedConversations;
    final nearby = context.ref.watch(chatNearbyDevicesProvider).values.where((d) {
      return !chat.conversations.containsKey(peerKeyOf(fingerprint: d.fingerprint, ip: d.ip));
    }).toList();

    return ListView(
      children: [
        if (conversations.isEmpty && nearby.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(t.chatPage.empty, textAlign: TextAlign.center),
          ),
        for (final conversation in conversations)
          _ConversationTile(
            conversation: conversation,
            lastMessage: chat.messagesOf(conversation.peerKey).lastOrNull,
            selected: conversation.peerKey == selectedPeerKey,
            onTap: () => onOpen(conversation.peerKey, null),
            onDeleted: onDeleted,
          ),
        if (nearby.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(t.chatPage.nearby, style: Theme.of(context).textTheme.titleSmall),
          ),
          for (final device in nearby)
            ListTile(
              leading: CircleAvatar(child: Icon(device.deviceType.icon)),
              title: Text(device.alias),
              subtitle: device.deviceModel == null ? null : Text(device.deviceModel!),
              selected: peerKeyOf(fingerprint: device.fingerprint, ip: device.ip) == selectedPeerKey,
              onTap: () => onOpen(peerKeyOf(fingerprint: device.fingerprint, ip: device.ip), device),
            ),
        ],
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final ChatMessage? lastMessage;
  final bool selected;
  final VoidCallback onTap;
  final void Function(String peerKey)? onDeleted;

  const _ConversationTile({
    required this.conversation,
    required this.lastMessage,
    required this.selected,
    required this.onTap,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final last = lastMessage;
    return ListTile(
      selected: selected,
      leading: CircleAvatar(child: Icon(conversationIcon(conversation.peerKey, conversation.deviceType))),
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
