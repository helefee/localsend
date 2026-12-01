import 'dart:async';

import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/provider/chat/chat_store.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// The storage backend of the chat history.
/// Overridden with a [FileChatStore] during app start, see `init.dart`.
final chatStoreProvider = Provider<ChatStore>((ref) => InMemoryChatStore());

/// All conversations and their messages.
final conversationProvider = ReduxProvider<ConversationService, ChatState>((ref) {
  return ConversationService(ref.read(chatStoreProvider));
});

class ChatState {
  final Map<String, Conversation> conversations;

  /// peerKey -> messages, oldest first.
  final Map<String, List<ChatMessage>> messages;

  /// The conversation currently shown on screen (its messages count as read).
  final String? openPeerKey;

  /// The device the open conversation has been started with, if it is not discovered (yet).
  final Device? openDevice;

  const ChatState({
    required this.conversations,
    required this.messages,
    required this.openPeerKey,
    this.openDevice,
  });

  /// Conversations ordered by the latest activity.
  List<Conversation> get sortedConversations => conversations.values.toList()..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));

  List<ChatMessage> messagesOf(String peerKey) => messages[peerKey] ?? const [];

  ChatMessage? findMessage(String peerKey, String messageId) {
    final list = messages[peerKey];
    if (list == null) {
      return null;
    }
    for (var i = list.length - 1; i >= 0; i--) {
      if (list[i].id == messageId) {
        return list[i];
      }
    }
    return null;
  }

  ChatState copyWith({
    Map<String, Conversation>? conversations,
    Map<String, List<ChatMessage>>? messages,
    String? Function()? openPeerKey,
    Device? Function()? openDevice,
  }) {
    return ChatState(
      conversations: conversations ?? this.conversations,
      messages: messages ?? this.messages,
      openPeerKey: openPeerKey != null ? openPeerKey() : this.openPeerKey,
      openDevice: openDevice != null ? openDevice() : this.openDevice,
    );
  }
}

class ConversationService extends ReduxNotifier<ChatState> {
  final ChatStore _store;

  ConversationService(this._store);

  @override
  ChatState init() {
    final initial = _store.initial;
    return ChatState(
      conversations: {...initial.conversations},
      messages: {
        for (final entry in initial.messages.entries) entry.key: List.unmodifiable(entry.value.map(resolveStaleMessage)),
      },
      openPeerKey: null,
    );
  }
}

/// Messages are loaded on app start: a session that was still running
/// when the app has been closed cannot be continued.
ChatMessage resolveStaleMessage(ChatMessage message) {
  if (message.state.isFinal) {
    return message;
  }
  if (message.direction == MessageDirection.incoming && message.state == MessageState.waitingAccept) {
    return message.copyWith(state: MessageState.expired);
  }
  return message.copyWith(state: MessageState.failed);
}

/// Information about the peer, updated with every message.
class ChatPeer {
  final String fingerprint;
  final String alias;
  final DeviceType deviceType;
  final String? deviceModel;
  final String? ip;
  final int? port;
  final bool https;

  const ChatPeer({
    required this.fingerprint,
    required this.alias,
    required this.deviceType,
    required this.deviceModel,
    required this.ip,
    required this.port,
    required this.https,
  });

  factory ChatPeer.fromDevice(Device device, {String? alias}) {
    return ChatPeer(
      fingerprint: device.fingerprint,
      alias: alias ?? device.alias,
      deviceType: device.deviceType,
      deviceModel: device.deviceModel,
      ip: device.ip,
      port: device.port,
      https: device.https,
    );
  }
}

/// Adds a message or replaces the message with the same id.
/// The original timestamp and position are kept on update.
class RecordMessageAction extends ReduxAction<ConversationService, ChatState> {
  final ChatPeer peer;
  final ChatMessage message;

  RecordMessageAction({required this.peer, required this.message});

  @override
  ChatState reduce() {
    final peerKey = message.peerKey;
    final oldMessages = state.messages[peerKey] ?? const <ChatMessage>[];
    final index = oldMessages.lastIndexWhere((m) => m.id == message.id);
    final isNew = index == -1;

    final ChatMessage stored;
    final List<ChatMessage> newMessages;
    if (isNew) {
      stored = message;
      newMessages = [...oldMessages, message];
      if (newMessages.length > maxMessagesPerConversation) {
        newMessages.removeAt(0);
      }
    } else {
      stored = message.copyWith(timestamp: oldMessages[index].timestamp);
      newMessages = [...oldMessages]..[index] = stored;
    }

    final old = state.conversations[peerKey];
    final unreadIncrement = isNew && message.direction == MessageDirection.incoming && state.openPeerKey != peerKey ? 1 : 0;
    final conversation = Conversation(
      peerKey: peerKey,
      fingerprint: peer.fingerprint,
      alias: peer.alias,
      deviceType: peer.deviceType,
      deviceModel: peer.deviceModel,
      ip: peer.ip,
      port: peer.port,
      https: peer.https,
      lastActivity: isNew || old == null ? stored.timestamp : old.lastActivity,
      unreadCount: (old?.unreadCount ?? 0) + unreadIncrement,
    );

    unawaited(notifier._store.saveMessage(conversation, stored));

    return state.copyWith(
      conversations: {...state.conversations, peerKey: conversation},
      messages: {...state.messages, peerKey: List.unmodifiable(newMessages)},
    );
  }
}

/// Sets the conversation shown on screen and marks it as read.
/// Pass null when the conversation is closed.
class OpenConversationAction extends ReduxAction<ConversationService, ChatState> {
  final String? peerKey;

  /// The device the conversation has been opened with (see [ChatState.openDevice]).
  final Device? device;

  OpenConversationAction(this.peerKey, {this.device});

  @override
  ChatState reduce() {
    final key = peerKey;
    final conversation = key == null ? null : state.conversations[key];
    if (conversation == null || conversation.unreadCount == 0) {
      return state.copyWith(openPeerKey: () => key, openDevice: () => device);
    }
    final updated = conversation.copyWith(unreadCount: 0);
    unawaited(notifier._store.saveConversation(updated));
    return state.copyWith(
      conversations: {...state.conversations, key!: updated},
      openPeerKey: () => key,
      openDevice: () => device,
    );
  }
}

/// Deletes a conversation including its messages (not the received files).
class DeleteConversationAction extends ReduxAction<ConversationService, ChatState> {
  final String peerKey;

  DeleteConversationAction(this.peerKey);

  @override
  ChatState reduce() {
    unawaited(notifier._store.deleteConversation(peerKey));
    return state.copyWith(
      conversations: {...state.conversations}..remove(peerKey),
      messages: {...state.messages}..remove(peerKey),
    );
  }
}
