import 'dart:io';

import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/provider/chat/chat_store.dart';
import 'package:localsend_app/provider/chat/legacy_history_import.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:test/test.dart';

ReceiveHistoryEntry _entry(String id, String alias, {bool isMessage = false, int minute = 0}) => ReceiveHistoryEntry(
  id: id,
  fileName: isMessage ? 'Hello $id' : '$id.jpg',
  fileType: isMessage ? FileType.text : FileType.image,
  path: isMessage ? null : '/downloads/$id.jpg',
  savedToGallery: false,
  isMessage: isMessage,
  fileSize: 10,
  senderAlias: alias,
  timestamp: DateTime.utc(2026, 11, 1, 12, minute),
);

FavoriteDevice _favorite(String fingerprint, String alias) =>
    FavoriteDevice(id: fingerprint, fingerprint: fingerprint, ip: '10.0.0.2', port: 53317, alias: alias);

void main() {
  test('entries of a favorite go into its conversation, the others into the old history', () {
    final import = buildLegacyImport(
      // newest first, like the receive history
      history: [_entry('c', 'Stranger', minute: 3), _entry('b', 'Laptop', isMessage: true, minute: 2), _entry('a', 'Laptop', minute: 1)],
      favorites: [_favorite('fp-laptop', 'Laptop')],
      existing: ChatSnapshot.empty,
    );

    final laptop = import.entries.singleWhere((e) => e.key.peerKey == 'fp-laptop');
    expect(laptop.key.alias, 'Laptop');
    expect(laptop.key.ip, '10.0.0.2');
    expect(laptop.key.lastActivity, DateTime.utc(2026, 11, 1, 12, 2));
    expect(laptop.value.map((m) => m.id), ['legacy-a', 'legacy-b'], reason: 'oldest first');
    expect(laptop.value.first.attachments.single.path, '/downloads/a.jpg');
    expect(laptop.value.first.attachments.single.status, AttachmentStatus.finished);
    expect(laptop.value.last.kind, MessageKind.text);
    expect(laptop.value.last.text, 'Hello b');
    expect(laptop.value.every((m) => m.senderAlias == null), isTrue);

    final legacy = import.entries.singleWhere((e) => e.key.peerKey == legacyPeerKey);
    expect(legacy.value.single.senderAlias, 'Stranger');
    expect(legacy.value.single.direction, MessageDirection.incoming);
  });

  test('an alias shared by two favorites cannot be assigned', () {
    final import = buildLegacyImport(
      history: [_entry('a', 'Phone')],
      favorites: [_favorite('fp-1', 'Phone'), _favorite('fp-2', 'Phone')],
      existing: ChatSnapshot.empty,
    );
    expect(import.keys.single.peerKey, legacyPeerKey);
  });

  test('entries already in the chat history are skipped', () {
    final existing = ChatSnapshot(
      conversations: const {},
      messages: {
        'fp': [
          ChatMessage(
            id: 'session',
            peerKey: 'fp',
            direction: MessageDirection.incoming,
            kind: MessageKind.files,
            text: null,
            attachments: const [
              ChatAttachment(fileId: 'a', fileName: 'a.jpg', fileType: FileType.image, size: 10, path: null, savedToGallery: false, status: null),
            ],
            sessionId: 'session',
            state: MessageState.done,
            errorMessage: null,
            timestamp: DateTime.utc(2026, 11, 1, 12),
          ),
          ChatMessage(
            id: 'text',
            peerKey: 'fp',
            direction: MessageDirection.incoming,
            kind: MessageKind.text,
            text: 'Hello b',
            attachments: const [],
            sessionId: 'text',
            state: MessageState.done,
            errorMessage: null,
            timestamp: DateTime.utc(2026, 11, 1, 12, 2, 30),
          ),
        ],
      },
    );
    final import = buildLegacyImport(
      history: [_entry('c', 'X'), _entry('b', 'X', isMessage: true, minute: 2), _entry('a', 'X')],
      favorites: const [],
      existing: existing,
    );
    expect(import.values.single.map((m) => m.id), ['legacy-c']);
  });

  test('the import is written to the chat store', () async {
    final dir = await Directory.systemTemp.createTemp('legacy_import_test');
    addTearDown(() => dir.delete(recursive: true));
    final store = await FileChatStore.open(dir, enabled: () => true);
    final import = buildLegacyImport(
      history: [_entry('b', 'Laptop', minute: 2), _entry('a', 'Stranger', minute: 1)],
      favorites: [_favorite('fp-laptop', 'Laptop')],
      existing: store.initial,
    );
    await writeLegacyImport(store, import);

    final reopened = await FileChatStore.open(dir, enabled: () => true);
    expect(reopened.initial.conversations.keys, unorderedEquals(['fp-laptop', legacyPeerKey]));
    expect(reopened.initial.messages[legacyPeerKey]!.single.senderAlias, 'Stranger');
    expect(reopened.initial.messages['fp-laptop']!.single.attachments.single.fileName, 'b.jpg');
  });
}
