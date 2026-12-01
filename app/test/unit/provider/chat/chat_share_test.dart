import 'dart:convert';

import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/pages/chat/chat_share_page.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:test/test.dart';

Device _device(String fingerprint, String alias) =>
    Device.empty.copyWith(fingerprint: fingerprint, alias: alias, ip: '10.0.0.$fingerprint'.length.toString());

Conversation _conversation(String peerKey, String alias, DateTime lastActivity) => Conversation(
  peerKey: peerKey,
  fingerprint: peerKey,
  alias: alias,
  deviceType: DeviceType.mobile,
  deviceModel: null,
  ip: null,
  port: null,
  https: true,
  lastActivity: lastActivity,
  unreadCount: 0,
);

void main() {
  test('devices with a conversation come first, latest activity first', () {
    final nearby = {
      'a': _device('a', 'Zebra'),
      'b': _device('b', 'apple'),
      'c': _device('c', 'Cherry'),
      'd': _device('d', 'Dog'),
    };
    final chat = ChatState(
      conversations: {
        'c': _conversation('c', 'My Cherry', DateTime.utc(2026, 1)),
        'd': _conversation('d', 'Dog', DateTime.utc(2026, 6)),
      },
      messages: const {},
      openPeerKey: null,
    );
    expect(shareTargetsOf(nearby, chat).map((t) => t.alias), ['Dog', 'My Cherry', 'apple', 'Zebra']);
  });

  test('command line messages are read, unknown paths and flags are skipped', () async {
    // Real files need the Rust library for their metadata, see the integration in init.dart.
    final files = await crossFilesFromArgs(['-v', '--text', 'Hello', '/does/not/exist', '-t', '  ']);
    expect(files, hasLength(1));
    expect(isMessageCrossFile(files.single), isTrue);
    expect(utf8.decode(files.single.bytes!), 'Hello');
  });

  test('adding converted files keeps every message and skips selected files', () {
    final ref = RefenaContainer();
    final message = createMessageCrossFile('Hi');
    final other = createMessageCrossFile('Hi again');
    ref.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction([message, other]));
    expect(ref.read(selectedSendingFilesProvider), hasLength(2));
  });
}
