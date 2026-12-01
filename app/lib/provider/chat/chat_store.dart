import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ChatStore');

/// Upper bound of messages kept per conversation, older ones are dropped on load.
const maxMessagesPerConversation = 2000;

/// The persisted conversations and messages.
class ChatSnapshot {
  final Map<String, Conversation> conversations;

  /// peerKey -> messages, oldest first.
  final Map<String, List<ChatMessage>> messages;

  const ChatSnapshot({required this.conversations, required this.messages});

  static const empty = ChatSnapshot(conversations: {}, messages: {});
}

/// Storage of the chat history.
abstract class ChatStore {
  /// The data that has been loaded on startup.
  ChatSnapshot get initial;

  /// Persists a new or updated [message] together with its [conversation].
  Future<void> saveMessage(Conversation conversation, ChatMessage message);

  /// Persists the conversation metadata only (e.g. the unread count).
  Future<void> saveConversation(Conversation conversation);

  Future<void> deleteConversation(String peerKey);
}

/// A store that keeps nothing. Used in tests and as fallback.
class InMemoryChatStore implements ChatStore {
  @override
  ChatSnapshot get initial => ChatSnapshot.empty;

  @override
  Future<void> saveMessage(Conversation conversation, ChatMessage message) async {}

  @override
  Future<void> saveConversation(Conversation conversation) async {}

  @override
  Future<void> deleteConversation(String peerKey) async {}
}

/// Stores the chat history as plain files:
///
/// - `index.json`: the list of conversations
/// - `<peer>.jsonl`: one message per line, append-only.
///   A message is appended again whenever its state changes; the last line wins.
///   The file is compacted on load when it contains too many outdated lines.
///
/// SharedPreferences is not used because it keeps everything in memory
/// and rewrites the whole value on every change.
class FileChatStore implements ChatStore {
  final Directory directory;

  /// Whether the history should be written to disk ("save to history" setting).
  final bool Function() enabled;

  @override
  final ChatSnapshot initial;

  final Map<String, Conversation> _conversations;

  /// Serializes all writes, so lines are never interleaved.
  Future<void> _queue = Future.value();

  FileChatStore._(this.directory, this.enabled, this.initial) : _conversations = {...initial.conversations};

  static Future<FileChatStore> open(Directory directory, {required bool Function() enabled}) async {
    ChatSnapshot snapshot;
    try {
      await directory.create(recursive: true);
      snapshot = await _load(directory);
    } catch (e) {
      _logger.warning('Could not load chat history', e);
      snapshot = ChatSnapshot.empty;
    }
    return FileChatStore._(directory, enabled, snapshot);
  }

  File get _indexFile => File('${directory.path}/index.json');

  File _messagesFile(String peerKey) => File('${directory.path}/${fileNameOfPeerKey(peerKey)}.jsonl');

  static Future<ChatSnapshot> _load(Directory directory) async {
    final indexFile = File('${directory.path}/index.json');
    if (!indexFile.existsSync()) {
      return ChatSnapshot.empty;
    }

    final conversations = <String, Conversation>{};
    final rawIndex = jsonDecode(await indexFile.readAsString()) as List<dynamic>;
    for (final raw in rawIndex) {
      try {
        final conversation = Conversation.fromJson(raw as Map<String, dynamic>);
        conversations[conversation.peerKey] = conversation;
      } catch (e) {
        _logger.warning('Skipping invalid conversation entry', e);
      }
    }

    final messages = <String, List<ChatMessage>>{};
    for (final peerKey in conversations.keys) {
      final file = File('${directory.path}/${fileNameOfPeerKey(peerKey)}.jsonl');
      if (!file.existsSync()) {
        messages[peerKey] = [];
        continue;
      }
      final lines = await file.readAsLines();
      final parsed = parseMessageLines(lines);
      messages[peerKey] = parsed.length > maxMessagesPerConversation ? parsed.sublist(parsed.length - maxMessagesPerConversation) : parsed;

      if (lines.length > 2 * messages[peerKey]!.length + 50) {
        await _writeLines(file, messages[peerKey]!);
      }
    }

    return ChatSnapshot(conversations: conversations, messages: messages);
  }

  static Future<void> _writeLines(File file, List<ChatMessage> messages) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(messages.map((m) => '${jsonEncode(m.toJson())}\n').join());
    await tmp.rename(file.path);
  }

  Future<void> _enqueue(Future<void> Function() task) {
    final next = _queue.then((_) => task()).catchError((Object e) {
      _logger.warning('Could not write chat history', e);
    });
    _queue = next;
    return next;
  }

  Future<void> _writeIndex() async {
    final tmp = File('${_indexFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(_conversations.values.map((c) => c.toJson()).toList()));
    await tmp.rename(_indexFile.path);
  }

  @override
  Future<void> saveMessage(Conversation conversation, ChatMessage message) {
    if (!enabled()) {
      return Future.value();
    }
    return _enqueue(() async {
      _conversations[conversation.peerKey] = conversation;
      await _messagesFile(conversation.peerKey).writeAsString('${jsonEncode(message.toJson())}\n', mode: FileMode.append, flush: true);
      await _writeIndex();
    });
  }

  @override
  Future<void> saveConversation(Conversation conversation) {
    if (!enabled()) {
      return Future.value();
    }
    return _enqueue(() async {
      _conversations[conversation.peerKey] = conversation;
      await _writeIndex();
    });
  }

  @override
  Future<void> deleteConversation(String peerKey) {
    return _enqueue(() async {
      _conversations.remove(peerKey);
      final file = _messagesFile(peerKey);
      if (file.existsSync()) {
        await file.delete();
      }
      await _writeIndex();
    });
  }

  /// Waits until all pending writes are done. Only for tests.
  Future<void> flush() => _queue;
}

/// Folds the lines of a message file: the last line of a message id wins,
/// the position of the first line is kept. Invalid lines are skipped.
List<ChatMessage> parseMessageLines(Iterable<String> lines) {
  final byId = <String, ChatMessage>{};
  for (final line in lines) {
    if (line.trim().isEmpty) {
      continue;
    }
    try {
      final message = ChatMessage.fromJson(jsonDecode(line) as Map<String, dynamic>);
      byId[message.id] = message; // keeps the insertion position of the first occurrence
    } catch (e) {
      _logger.warning('Skipping invalid chat message line', e);
    }
  }
  return byId.values.toList()..sort((a, b) => a.timestamp.compareTo(b.timestamp));
}

/// A file name that is valid on every platform.
String fileNameOfPeerKey(String peerKey) {
  return peerKey.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
}
