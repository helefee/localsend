import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/persistence/conversation.dart';
import 'package:localsend_app/pages/chat/chat_home_state.dart';
import 'package:localsend_app/pages/chat/chat_list_view.dart';
import 'package:localsend_app/pages/chat/chat_thread_page.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/pages/settings/settings_page.dart';
import 'package:localsend_app/pages/tabs/chats_tab.dart';
import 'package:localsend_app/provider/chat/chat_store.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:system_date_time_format/system_date_time_format.dart';

class _Store extends InMemoryChatStore {
  @override
  ChatSnapshot get initial => ChatSnapshot(
    conversations: {
      'peer': Conversation(
        peerKey: 'peer',
        fingerprint: 'peer',
        alias: 'Nice Banana',
        deviceType: DeviceType.mobile,
        deviceModel: 'Pixel',
        ip: '192.168.1.2',
        port: 53317,
        https: true,
        lastActivity: DateTime.utc(2026, 12, 1, 12),
        unreadCount: 2,
      ),
    },
    messages: {
      'peer': [
        ChatMessage(
          id: 'm1',
          peerKey: 'peer',
          direction: MessageDirection.incoming,
          kind: MessageKind.text,
          text: 'Hello from the phone',
          attachments: const [],
          sessionId: 'm1',
          state: MessageState.done,
          errorMessage: null,
          timestamp: DateTime.utc(2026, 12, 1, 12),
        ),
      ],
    },
  );
}

const _me = ChatIdentity(
  alias: 'Clever Mango',
  deviceType: DeviceType.desktop,
  receiving: true,
  port: 53317,
  localIps: ['192.168.1.42'],
  quickSave: false,
  quickSaveFromFavorites: false,
);

const _scan = ChatScanState(spinning: false, scanningWithoutAnimation: false, localIps: ['192.168.1.42']);

Future<RefenaContainer> _pump(
  WidgetTester tester,
  Size size, {
  Map<String, Device> nearby = const {},
  List<CrossFile> pending = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  const channel = MethodChannel('system_date_time_format');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    return switch (call.method) {
      'getDateFormat' => 'dd/MM/y',
      'getTimeFormat' => 'HH:mm',
      _ => null,
    };
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  final container = RefenaContainer(
    overrides: [
      chatStoreProvider.overrideWithValue(_Store()),
      chatNearbyDevicesProvider.overrideWithBuilder((ref) => nearby),
      chatIdentityProvider.overrideWithBuilder((ref) => _me),
      chatScanStateProvider.overrideWithBuilder((ref) => _scan),
      chatSettingsBodyProvider.overrideWithBuilder((ref) => const Text('Settings body')),
    ],
  );
  container.redux(selectedSendingFilesProvider).dispatch(AddCrossFilesAction(pending));
  await tester.pumpWidget(
    RefenaScope.withContainer(
      container: container,
      child: const SDTFScope(
        child: MaterialApp(home: Scaffold(body: ChatsTab())),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.en));

  testWidgets('wide screens show the list and the selected conversation side by side', (tester) async {
    final container = await _pump(tester, const Size(1000, 800));

    expect(find.text('Nice Banana'), findsOneWidget);
    expect(find.text(t.chatPage.selectConversation), findsOneWidget);
    expect(find.byType(ChatThreadPage), findsNothing);

    await tester.tap(find.text('Nice Banana'));
    await tester.pumpAndSettle();

    expect(find.byType(ChatThreadPage), findsOneWidget);
    expect(find.descendant(of: find.byType(ChatThreadPage), matching: find.text('Hello from the phone')), findsOneWidget);
    // The list stays visible next to the conversation.
    expect(find.byType(ChatListView), findsOneWidget);
    expect(container.read(conversationProvider).openPeerKey, 'peer');
    expect(container.read(conversationProvider).conversations['peer']!.unreadCount, 0);
  });

  testWidgets('phones open the conversation as a new page', (tester) async {
    final container = await _pump(tester, const Size(400, 800));

    expect(find.text(t.chatPage.selectConversation), findsNothing);
    await tester.tap(find.text('Nice Banana'));
    await tester.pumpAndSettle();

    expect(find.byType(ChatThreadPage), findsOneWidget);
    expect(find.byType(ChatListView, skipOffstage: true), findsNothing);
    expect(find.descendant(of: find.byType(ChatThreadPage), matching: find.text('Hello from the phone')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ChatListView), findsOneWidget);
    expect(container.read(conversationProvider).openPeerKey, isNull);
    // The selection of the two-pane layout is not used on phones.
    expect(container.read(chatSelectionProvider), isNull);
  });

  testWidgets('a conversation pushed on a narrow window shows the drop hint', (tester) async {
    final device = Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana', ip: '192.168.1.2');
    final container = await _pump(tester, const Size(400, 800), nearby: {'peer': device});
    await tester.tap(find.text('Nice Banana'));
    await tester.pumpAndSettle();
    expect(find.text(t.chatPage.dropToSend(alias: 'Nice Banana')), findsNothing);

    container.notifier(chatDropHoverProvider).setState((_) => true);
    await tester.pump();
    expect(find.text(t.chatPage.dropToSend(alias: 'Nice Banana')), findsOneWidget);
    expect(chatDropTarget(currentTab: HomeTab.chats, chat: container.read(conversationProvider), nearby: {'peer': device}), device);
  });

  testWidgets('the list shows this device, the conversations and the nearby devices (former receive and send tabs)', (tester) async {
    final stranger = Device.empty.copyWith(fingerprint: 'stranger', alias: 'Brave Kiwi', ip: '192.168.1.9');
    await _pump(tester, const Size(400, 800), nearby: {'stranger': stranger});

    expect(find.text('Clever Mango'), findsOneWidget);
    expect(find.text('#42 · ${t.chatPage.me.ready}'), findsOneWidget);
    expect(find.text('Nice Banana'), findsOneWidget);
    expect(find.text(t.chatPage.nearby), findsOneWidget);
    expect(find.text('Brave Kiwi'), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.scan), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.manualAddress), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.favorites), findsOneWidget);
    expect(find.text(t.chatPage.nearbyEmpty), findsNothing);
    // Nothing pending.
    expect(find.byKey(const ValueKey('pending-selection')), findsNothing);
  });

  testWidgets('a nearby device without conversation opens a new chat', (tester) async {
    final stranger = Device.empty.copyWith(fingerprint: 'stranger', alias: 'Brave Kiwi', ip: '192.168.1.9');
    final container = await _pump(tester, const Size(1000, 800), nearby: {'stranger': stranger});
    await tester.tap(find.text('Brave Kiwi'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatThreadPage), findsOneWidget);
    expect(container.read(chatSelectionProvider)?.device, stranger);
    expect(find.byKey(const ValueKey('chat-attach')), findsOneWidget);
  });

  testWidgets('without nearby devices, the list explains how to find them', (tester) async {
    await _pump(tester, const Size(400, 800));
    expect(find.text(t.chatPage.nearbyEmpty), findsOneWidget);
    expect(find.text(t.troubleshootPage.title), findsOneWidget);
  });

  testWidgets('the receive settings show the former receive tab', (tester) async {
    await _pump(tester, const Size(400, 800));
    await tester.tap(find.byKey(const ValueKey('my-device')));
    await tester.pumpAndSettle();
    expect(find.text(t.chatPage.me.receiving), findsOneWidget);
    expect(find.text('192.168.1.42'), findsOneWidget);
    expect(find.text(t.general.quickSave), findsOneWidget);
    expect(find.text(t.chatPage.me.receiveViaLink), findsOneWidget);
    expect(find.text(t.receiveHistoryPage.title), findsOneWidget);
  });

  testWidgets('pending items are offered on the list and in an open conversation', (tester) async {
    final device = Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana', ip: '192.168.1.2');
    await _pump(tester, const Size(1000, 800), nearby: {'peer': device}, pending: [createMessageCrossFile('Look at this')]);

    expect(find.text(t.chatPage.pending.chooseDevice), findsOneWidget);
    expect(find.text('Look at this'), findsOneWidget);

    await tester.tap(find.text('Nice Banana').first);
    await tester.pumpAndSettle();
    expect(find.text(t.chatPage.pending.sendHere), findsOneWidget);
  });

  testWidgets('the attach menu replaces the selection of the former send tab', (tester) async {
    final device = Device.empty.copyWith(fingerprint: 'peer', alias: 'Nice Banana', ip: '192.168.1.2');
    await _pump(tester, const Size(1000, 800), nearby: {'peer': device});
    await tester.tap(find.text('Nice Banana').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-attach')));
    await tester.pumpAndSettle();
    for (final option in FilePickerOption.getOptionsForPlatform()) {
      expect(find.text(option.label), findsOneWidget);
    }
  });

  testWidgets('the toolbar sits under the list, with a tooltip on every button', (tester) async {
    await _pump(tester, const Size(1000, 800));

    expect(find.byKey(const ValueKey('chat-list-toolbar')), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.settings), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.scan), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.manualAddress), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.favorites), findsOneWidget);
    // The nearby header is only the title: the actions live in the toolbar.
    expect(
      find.descendant(of: find.byKey(const ValueKey('nearby-header')), matching: find.byType(IconButton)),
      findsNothing,
    );
    // All four toolbar buttons share the same size.
    final toolbar = find.byKey(const ValueKey('chat-list-toolbar'));
    final buttons = tester.widgetList<IconButton>(find.descendant(of: toolbar, matching: find.byType(IconButton))).toList();
    expect(buttons, hasLength(4));
    expect({for (final b in buttons) tester.getSize(find.byWidget(b))}, {const Size(48, 48)});
  });

  testWidgets('on a narrow window the same toolbar replaces the chats/settings navigation bar', (tester) async {
    await _pump(tester, const Size(400, 800));
    expect(find.byKey(const ValueKey('chat-list-toolbar')), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip(t.chatPage.toolbar.settings), findsOneWidget);
    expect(find.byTooltip(t.chatPage.toolbar.scan), findsOneWidget);
  });

  testWidgets('on a wide window, settings opens in the detail pane and can be closed', (tester) async {
    final container = await _pump(tester, const Size(1000, 800));

    expect(find.text('Settings body'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('toolbar-settings')));
    await tester.pumpAndSettle();
    expect(container.read(chatSettingsOpenProvider), isTrue);
    expect(find.text('Settings body'), findsOneWidget);
    expect(find.text(t.settingsTab.title), findsOneWidget);
    expect(find.byType(ChatThreadPage), findsNothing);
    expect(find.text(t.chatPage.selectConversation), findsNothing);

    await tester.tap(find.byTooltip(t.general.close));
    await tester.pumpAndSettle();
    expect(container.read(chatSettingsOpenProvider), isFalse);
    expect(find.text('Settings body'), findsNothing);
    expect(find.text(t.chatPage.selectConversation), findsOneWidget);
  });

  testWidgets('opening a conversation closes settings and shows the chat again', (tester) async {
    final container = await _pump(tester, const Size(1000, 800));
    await tester.tap(find.text('Nice Banana'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatThreadPage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('toolbar-settings')));
    await tester.pumpAndSettle();
    expect(find.text('Settings body'), findsOneWidget);
    expect(find.byType(ChatThreadPage), findsNothing);

    await tester.tap(find.text('Nice Banana'));
    await tester.pumpAndSettle();
    expect(container.read(chatSettingsOpenProvider), isFalse);
    expect(find.byType(ChatThreadPage), findsOneWidget);
    expect(find.text('Settings body'), findsNothing);
  });

  testWidgets('on a narrow window, settings opens as a page with a way back', (tester) async {
    await _pump(tester, const Size(400, 800));
    await tester.tap(find.byKey(const ValueKey('toolbar-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Settings body'), findsOneWidget);
    expect(find.byType(ChatListView, skipOffstage: true), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.byType(ChatListView), findsOneWidget);
  });
}
