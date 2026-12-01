import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_app/util/system_date_time_formatter.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// All conversations, latest first, plus nearby devices without a conversation.
class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.ref.watch(conversationProvider);
    final conversations = chat.sortedConversations;
    final nearby = context.ref.watch(nearbyDevicesProvider.select((s) => s.allDevices)).values.where((d) {
      return !chat.conversations.containsKey(peerKeyOf(fingerprint: d.fingerprint, ip: d.ip));
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(t.chatPage.title)),
      body: ListView(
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
                onTap: () async {
                  await context.push(
                    () => ChatThreadPage(
                      peerKey: peerKeyOf(fingerprint: device.fingerprint, ip: device.ip),
                      device: device,
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final ChatMessage? lastMessage;

  const _ConversationTile({required this.conversation, required this.lastMessage});

  @override
  Widget build(BuildContext context) {
    final last = lastMessage;
    return ListTile(
      leading: CircleAvatar(child: Icon(conversation.deviceType.icon)),
      title: Text(conversation.alias, maxLines: 1, overflow: TextOverflow.ellipsis),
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
      onTap: () async {
        await context.push(() => ChatThreadPage(peerKey: conversation.peerKey));
      },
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
