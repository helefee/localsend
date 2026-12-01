import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:test/test.dart';

void main() {
  final device = Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana');
  ChatState chat({String? openPeerKey, Device? openDevice}) =>
      ChatState(conversations: const {}, messages: const {}, openPeerKey: openPeerKey, openDevice: openDevice);

  test('files dropped on an open conversation go to its device', () {
    expect(
      chatDropTarget(
        currentTab: HomeTab.chats,
        chat: chat(openPeerKey: 'peer'),
        nearby: {'peer': device},
      ),
      device,
    );
  });

  test('the device the conversation has been opened with is used when it is not discovered', () {
    expect(
      chatDropTarget(
        currentTab: HomeTab.chats,
        chat: chat(openPeerKey: 'peer', openDevice: device),
        nearby: const {},
      ),
      device,
    );
  });

  test('without an open conversation, or on another tab, the files become pending and "Send to…" asks for the device', () {
    expect(chatDropTarget(currentTab: HomeTab.chats, chat: chat(), nearby: {'peer': device}), isNull);
    expect(
      chatDropTarget(
        currentTab: HomeTab.settings,
        chat: chat(openPeerKey: 'peer'),
        nearby: {'peer': device},
      ),
      isNull,
    );
    expect(
      chatDropTarget(
        currentTab: HomeTab.chats,
        chat: chat(openPeerKey: 'peer'),
        nearby: const {},
      ),
      isNull,
    );
  });
}
