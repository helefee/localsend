import 'package:collection/collection.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/provider/chat/chat_store.dart';
import 'package:localsend_isolates/model/device.dart';

/// The messages to add to the chat history, grouped by conversation.
typedef LegacyImport = Map<Conversation, List<ChatMessage>>;

/// Converts the old receive history (`ls_receive_history`, at most 30 entries) into chat messages.
///
/// The entries only know the alias of the sender, not its fingerprint:
/// - an alias that belongs to exactly one favorite goes into the conversation with that favorite,
/// - everything else goes into one read-only conversation ([legacyPeerKey]) with the alias on each message.
///
/// Entries that are already part of the chat history (received since the chat exists) are skipped.
LegacyImport buildLegacyImport({
  required List<ReceiveHistoryEntry> history,
  required List<FavoriteDevice> favorites,
  required ChatSnapshot existing,
}) {
  final favoritesByAlias = groupBy(favorites, (FavoriteDevice f) => f.alias);
  final existingFileIds = {
    for (final messages in existing.messages.values)
      for (final message in messages)
        if (message.direction == MessageDirection.incoming)
          for (final attachment in message.attachments) attachment.fileId,
  };
  final existingTexts = [
    for (final messages in existing.messages.values)
      for (final message in messages)
        if (message.direction == MessageDirection.incoming && message.kind == MessageKind.text) message,
  ];

  bool alreadyImported(ReceiveHistoryEntry entry) {
    if (!entry.isMessage) {
      return existingFileIds.contains(entry.id);
    }
    return existingTexts.any((m) => m.text == entry.fileName && m.timestamp.difference(entry.timestamp).abs() < const Duration(minutes: 2));
  }

  final byPeer = <String, List<ChatMessage>>{};
  final favoriteOfPeer = <String, FavoriteDevice>{};
  for (final entry in history) {
    if (alreadyImported(entry)) {
      continue;
    }
    final candidates = favoritesByAlias[entry.senderAlias] ?? const [];
    final favorite = candidates.length == 1 && candidates.first.fingerprint.isNotEmpty ? candidates.first : null;
    final peerKey = favorite?.fingerprint ?? legacyPeerKey;
    if (favorite != null) {
      favoriteOfPeer[peerKey] = favorite;
    }
    byPeer.putIfAbsent(peerKey, () => []).add(_messageOf(entry, peerKey: peerKey, withAlias: favorite == null));
  }

  final result = <Conversation, List<ChatMessage>>{};
  for (final MapEntry(key: peerKey, value: messages) in byPeer.entries) {
    messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final newest = messages.last.timestamp;
    final old = existing.conversations[peerKey];
    final favorite = favoriteOfPeer[peerKey];
    final conversation =
        old?.copyWith(lastActivity: old.lastActivity.isAfter(newest) ? old.lastActivity : newest) ??
        Conversation(
          peerKey: peerKey,
          fingerprint: favorite?.fingerprint ?? '',
          alias: favorite?.alias ?? '',
          deviceType: favorite != null ? DeviceType.mobile : DeviceType.server,
          deviceModel: null,
          ip: favorite?.ip,
          port: favorite?.port,
          https: true,
          lastActivity: newest,
          unreadCount: 0,
        );
    result[conversation] = messages;
  }
  return result;
}

ChatMessage _messageOf(ReceiveHistoryEntry entry, {required String peerKey, required bool withAlias}) {
  return ChatMessage(
    id: 'legacy-${entry.id}',
    peerKey: peerKey,
    direction: MessageDirection.incoming,
    kind: entry.isMessage ? MessageKind.text : MessageKind.files,
    text: entry.isMessage ? entry.fileName : null,
    attachments: entry.isMessage
        ? const []
        : [
            ChatAttachment(
              fileId: entry.id,
              fileName: entry.fileName,
              fileType: entry.fileType,
              size: entry.fileSize,
              path: entry.path,
              savedToGallery: entry.savedToGallery,
              status: AttachmentStatus.finished,
            ),
          ],
    sessionId: null,
    state: MessageState.done,
    errorMessage: null,
    timestamp: entry.timestamp.toUtc(),
    senderAlias: withAlias ? entry.senderAlias : null,
  );
}

/// Writes [import] into [store]. The store has to be opened again to load the result.
Future<void> writeLegacyImport(FileChatStore store, LegacyImport import) async {
  for (final MapEntry(key: conversation, value: messages) in import.entries) {
    for (final message in messages) {
      await store.saveMessage(conversation, message);
    }
  }
  await store.flush();
}
