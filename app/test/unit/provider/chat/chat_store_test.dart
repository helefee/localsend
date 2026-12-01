import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/provider/chat/chat_store.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:test/test.dart';

Conversation _conversation(String peerKey) => Conversation(
  peerKey: peerKey,
  fingerprint: peerKey,
  alias: 'Nice Banana',
  deviceType: DeviceType.mobile,
  deviceModel: 'Pixel',
  ip: '192.168.1.2',
  port: 53317,
  https: true,
  lastActivity: DateTime.utc(2026, 12, 1, 12),
  unreadCount: 0,
);

ChatMessage _message(String id, {String peerKey = 'abc', MessageState state = MessageState.waitingAccept, int minute = 0}) => ChatMessage(
  id: id,
  peerKey: peerKey,
  direction: MessageDirection.incoming,
  kind: MessageKind.files,
  text: null,
  attachments: [
    ChatAttachment(
      fileId: 'f-$id',
      fileName: 'photo.jpg',
      fileType: FileType.image,
      size: 42,
      path: state == MessageState.done ? '/downloads/photo.jpg' : null,
      savedToGallery: false,
      status: state == MessageState.done ? AttachmentStatus.finished : null,
    ),
  ],
  sessionId: id,
  state: state,
  errorMessage: null,
  timestamp: DateTime.utc(2026, 12, 1, 12, minute),
);

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('chat_store_test');
  });

  tearDown(() {
    dir.deleteSync(recursive: true);
  });

  test('messages survive a restart and the last state wins', () async {
    final store = await FileChatStore.open(dir, enabled: () => true);
    expect(store.initial.conversations, isEmpty);

    await store.saveMessage(_conversation('abc'), _message('1'));
    await store.saveMessage(_conversation('abc'), _message('2', minute: 1));
    await store.saveMessage(_conversation('abc'), _message('1', state: MessageState.done));
    await store.flush();

    final reopened = await FileChatStore.open(dir, enabled: () => true);
    expect(reopened.initial.conversations.keys, ['abc']);
    final messages = reopened.initial.messages['abc']!;
    expect(messages.map((m) => m.id), ['1', '2']);
    expect(messages.first.state, MessageState.done);
    expect(messages.first.attachments.single.path, '/downloads/photo.jpg');
    expect(messages.first.attachments.single.status, AttachmentStatus.finished);
  });

  test('nothing is written when the history is disabled', () async {
    final store = await FileChatStore.open(dir, enabled: () => false);
    await store.saveMessage(_conversation('abc'), _message('1'));
    await store.flush();
    expect(dir.listSync(), isEmpty);
  });

  test('deleting a conversation removes its file', () async {
    final store = await FileChatStore.open(dir, enabled: () => true);
    await store.saveMessage(_conversation('abc'), _message('1'));
    await store.saveMessage(_conversation('ip:10.0.0.1'), _message('2', peerKey: 'ip:10.0.0.1'));
    await store.deleteConversation('abc');
    await store.flush();

    expect(File('${dir.path}/abc.jsonl').existsSync(), isFalse);
    expect(File('${dir.path}/ip_10_0_0_1.jsonl').existsSync(), isTrue);
    final reopened = await FileChatStore.open(dir, enabled: () => true);
    expect(reopened.initial.conversations.keys, ['ip:10.0.0.1']);
  });

  test('outdated lines are compacted on load', () async {
    final store = await FileChatStore.open(dir, enabled: () => true);
    for (var i = 0; i < 100; i++) {
      await store.saveMessage(_conversation('abc'), _message('1', state: i.isEven ? MessageState.transferring : MessageState.done));
    }
    await store.flush();
    expect(File('${dir.path}/abc.jsonl').readAsLinesSync(), hasLength(100));

    final reopened = await FileChatStore.open(dir, enabled: () => true);
    expect(reopened.initial.messages['abc']!.single.state, MessageState.done);
    expect(File('${dir.path}/abc.jsonl').readAsLinesSync(), hasLength(1));
  });

  test('invalid lines are skipped', () {
    final valid = jsonEncode(_message('1').toJson());
    final messages = parseMessageLines(['', '{not json', valid, '{"id": 1}']);
    expect(messages.map((m) => m.id), ['1']);
  });

  test('peer keys are converted to safe file names', () {
    expect(fileNameOfPeerKey('ip:192.168.1.2'), 'ip_192_168_1_2');
    expect(fileNameOfPeerKey('AbC-123_x'), 'AbC-123_x');
    expect(fileNameOfPeerKey('../evil'), '___evil');
  });
}
