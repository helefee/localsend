import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/state/server/receive_session_state.dart';
import 'package:localsend_app/model/state/server/receiving_file.dart';
import 'package:localsend_app/model/state/server/server_state.dart';
import 'package:localsend_app/pages/home_page.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/chat/incoming_request_router.dart';
import 'package:localsend_app/provider/network/server/controller/receive_controller.dart';
import 'package:localsend_app/provider/network/server/server_utils.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/dto/file_dto.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:mockito/mockito.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:test/test.dart';

class _SyncState extends Fake implements SyncState {}

bool _decide({
  bool appInForeground = true,
  bool anonymousSender = false,
  bool webUpload = false,
  HomeTab currentTab = HomeTab.chats,
  bool atRootRoute = true,
  String? openPeerKey,
  String peerKey = 'peer',
}) {
  return shouldHandleRequestInChat(
    appInForeground: appInForeground,
    anonymousSender: anonymousSender,
    webUpload: webUpload,
    currentTab: currentTab,
    atRootRoute: atRootRoute,
    openPeerKey: openPeerKey,
    peerKey: peerKey,
  );
}

ReceiveSessionState _session(SessionStatus status) => ReceiveSessionState(
  sessionId: 'r1',
  status: status,
  sender: Device.empty.copyWith(fingerprint: 'peer', ip: '192.168.1.2'),
  senderAlias: 'My Phone',
  files: {
    'a': const ReceivingFile(
      file: FileDto(id: 'a', fileName: 'a.jpg', size: 10, fileType: FileType.image, hash: null, preview: null, metadata: null),
      token: null,
      desiredName: null,
      path: null,
      savedToGallery: false,
      errorMessage: null,
    ),
  },
  startTime: null,
  endTime: null,
  destinationDirectory: '/downloads',
  cacheDirectory: '/cache',
  saveToGallery: false,
  createdDirectories: {},
);

void main() {
  group('shouldHandleRequestInChat', () {
    test('uses the chat when the chats tab is visible', () {
      expect(_decide(), isTrue);
    });

    test('uses the chat when the conversation with the sender is open', () {
      expect(_decide(openPeerKey: 'peer', atRootRoute: false, currentTab: HomeTab.settings), isTrue);
    });

    test('falls back to the receive page', () {
      expect(_decide(appInForeground: false), isFalse, reason: 'app in background');
      expect(_decide(anonymousSender: true), isFalse, reason: 'browser upload');
      expect(_decide(webUpload: true), isFalse, reason: 'receive via link');
      expect(_decide(currentTab: HomeTab.settings), isFalse, reason: 'other tab');
      expect(_decide(atRootRoute: false), isFalse, reason: 'another page is open');
      expect(_decide(atRootRoute: false, openPeerKey: 'other'), isFalse, reason: 'another conversation is open');
    });
  });

  test('requests that were still running when the app was closed are not shown as waiting', () {
    ChatMessage message(MessageDirection direction, MessageState state) => ChatMessage(
      id: 'm',
      peerKey: 'peer',
      direction: direction,
      kind: MessageKind.files,
      text: null,
      attachments: const [],
      sessionId: 'm',
      state: state,
      errorMessage: null,
      timestamp: DateTime.utc(2026),
    );

    expect(resolveStaleMessage(message(MessageDirection.incoming, MessageState.waitingAccept)).state, MessageState.expired);
    expect(resolveStaleMessage(message(MessageDirection.incoming, MessageState.transferring)).state, MessageState.failed);
    expect(resolveStaleMessage(message(MessageDirection.outgoing, MessageState.waitingAccept)).state, MessageState.failed);
    expect(resolveStaleMessage(message(MessageDirection.incoming, MessageState.done)).state, MessageState.done);
  });

  group('ReceiveController chat actions', () {
    late RefenaContainer ref;
    late ServerState? state;
    late ReceiveController controller;

    setUp(() {
      ref = RefenaContainer(
        overrides: [
          parentIsolateProvider.overrideWithReducer(
            notifier: (_) => IsolateController(initialState: ParentIsolateState.initial(_SyncState())),
            reducer: {IsolateHttpServerPrepareUploadDecisionAction: null},
          ),
        ],
      );
      state = ServerState(alias: 'me', port: 53317, https: true, session: _session(SessionStatus.waiting), web: null);
      late final ServerUtils utils;
      utils = ServerUtils(
        refFunc: () => ref,
        getState: () => state!,
        getStateOrNull: () => state,
        setState: (builder) {
          final prev = state;
          state = builder(state);
          controller.onSessionChanged(prev?.session, state?.session);
        },
      );
      controller = ReceiveController(utils);
    });

    test('a stale request cannot be answered', () async {
      expect(controller.declineRequestFromChat('other'), isFalse);
      expect(await controller.acceptRequestFromChat('other'), isFalse);
      expect(controller.openReceivePageFromChat('other'), isFalse);
      expect(state!.session, isNotNull);
    });

    test('declining closes the session', () {
      expect(controller.declineRequestFromChat('r1'), isTrue);
      expect(state!.session, isNull);
    });

    test('a request canceled by the sender is closed automatically when handled in the chat', () async {
      controller.debugChatSessionId = 'r1';
      final prev = state!.session!;
      state = state!.copyWith(session: prev.copyWith(status: SessionStatus.canceledBySender));
      controller.onSessionChanged(prev, state!.session);
      expect(state!.session, isNotNull);

      await Future<void>.delayed(Duration.zero);
      expect(state!.session, isNull);
    });

    test('a session with failed files stays open for a retry, then it is closed', () async {
      ReceiveController.failedSessionCloseDelay = const Duration(milliseconds: 20);
      addTearDown(() => ReceiveController.failedSessionCloseDelay = const Duration(seconds: 30));
      controller.debugChatSessionId = 'r1';
      final prev = state!.session!;
      state = state!.copyWith(session: prev.copyWith(status: SessionStatus.finishedWithErrors));
      controller.onSessionChanged(prev, state!.session);

      await Future<void>.delayed(Duration.zero);
      expect(state!.session, isNotNull);

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(state!.session, isNull);
    });

    test('a retry by the sender keeps the session open', () async {
      ReceiveController.failedSessionCloseDelay = const Duration(milliseconds: 20);
      addTearDown(() => ReceiveController.failedSessionCloseDelay = const Duration(seconds: 30));
      controller.debugChatSessionId = 'r1';
      final waiting = state!.session!;
      final failed = waiting.copyWith(status: SessionStatus.finishedWithErrors);
      state = state!.copyWith(session: failed);
      controller.onSessionChanged(waiting, failed);
      final retrying = failed.copyWith(status: SessionStatus.sending);
      state = state!.copyWith(session: retrying);
      controller.onSessionChanged(failed, retrying);

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(state!.session?.status, SessionStatus.sending);
    });
  });
}
