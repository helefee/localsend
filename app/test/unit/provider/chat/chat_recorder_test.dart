import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/state/send/send_session_state.dart';
import 'package:localsend_app/model/state/send/sending_file.dart';
import 'package:localsend_app/model/state/server/receive_session_state.dart';
import 'package:localsend_app/model/state/server/receiving_file.dart';
import 'package:localsend_app/provider/chat/chat_recorder.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/dto/file_dto.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:test/test.dart';

Device _device({String fingerprint = 'peer', String? ip = '192.168.1.2'}) => Device(
  signalingId: null,
  ip: ip,
  version: '2.1',
  port: 53317,
  https: true,
  fingerprint: fingerprint,
  alias: 'Nice Banana',
  deviceModel: 'Pixel',
  deviceType: DeviceType.mobile,
  download: false,
  channels: const [],
);

FileDto _file(String id, {FileType type = FileType.image, String? preview}) => FileDto(
  id: id,
  fileName: '$id.${type == FileType.text ? 'txt' : 'jpg'}',
  size: 10,
  fileType: type,
  hash: null,
  preview: preview,
  metadata: null,
);

SendingFile _sending(FileDto file, {String? token, String? error}) => SendingFile(
  file: file,
  token: token,
  thumbnail: null,
  asset: null,
  path: '/pictures/${file.fileName}',
  bytes: null,
  errorMessage: error,
);

SendSessionState _send(SessionStatus status, List<SendingFile> files, {String? error}) => SendSessionState(
  sessionId: 's1',
  remoteSessionId: null,
  background: true,
  status: status,
  target: _device(),
  files: {for (final f in files) f.file.id: f},
  hashedFileCount: files.length,
  startTime: null,
  endTime: null,
  sendingTasks: null,
  errorMessage: error,
);

ReceivingFile _receiving(FileDto file, {String? desiredName, String? path, String? error}) => ReceivingFile(
  file: file,
  token: null,
  desiredName: desiredName,
  path: path,
  savedToGallery: false,
  errorMessage: error,
);

ReceiveSessionState _receive(SessionStatus status, List<ReceivingFile> files, {Device? sender}) => ReceiveSessionState(
  sessionId: 'r1',
  status: status,
  sender: sender ?? _device(),
  senderAlias: 'My Phone',
  files: {for (final f in files) f.file.id: f},
  startTime: null,
  endTime: null,
  destinationDirectory: '/downloads',
  cacheDirectory: '/cache',
  saveToGallery: false,
  createdDirectories: {},
);

void main() {
  group('messageFromSendSession', () {
    test('maps a text message', () {
      final message = messageFromSendSession(_send(SessionStatus.waiting, [_sending(_file('t', type: FileType.text, preview: 'Hi'))]));
      expect(message.kind, MessageKind.text);
      expect(message.text, 'Hi');
      expect(message.attachments, isEmpty);
      expect(message.state, MessageState.waitingAccept);
      expect(message.peerKey, 'peer');
      expect(message.direction, MessageDirection.outgoing);
    });

    test('maps the session states', () {
      final files = [_sending(_file('a'), token: 't'), _sending(_file('b'), token: 't')];
      expect(messageFromSendSession(_send(SessionStatus.sending, files)).state, MessageState.transferring);
      expect(messageFromSendSession(_send(SessionStatus.finished, files)).state, MessageState.done);
      expect(messageFromSendSession(_send(SessionStatus.declined, [_sending(_file('a'))])).state, MessageState.declined);
      expect(messageFromSendSession(_send(SessionStatus.recipientBusy, [_sending(_file('a'))])).state, MessageState.busy);
      expect(messageFromSendSession(_send(SessionStatus.canceledByReceiver, files)).state, MessageState.canceled);
    });

    test('a partially accepted session is partial and the skipped file is marked', () {
      final message = messageFromSendSession(_send(SessionStatus.finished, [_sending(_file('a'), token: 't'), _sending(_file('b'))]));
      expect(message.state, MessageState.partial);
      expect(message.attachments.map((a) => a.status), [AttachmentStatus.finished, AttachmentStatus.skipped]);
    });

    test('an unreachable receiver fails the message', () {
      final message = messageFromSendSession(_send(SessionStatus.finishedWithErrors, [_sending(_file('a'))], error: 'unreachable'));
      expect(message.state, MessageState.failed);
      expect(message.errorMessage, 'unreachable');
      expect(message.attachments.single.status, isNull);
    });

    test('a failed file during the transfer makes the message partial', () {
      final message = messageFromSendSession(
        _send(SessionStatus.finishedWithErrors, [_sending(_file('a'), token: 't'), _sending(_file('b'), token: 't', error: 'io')]),
      );
      expect(message.state, MessageState.partial);
      expect(message.attachments.map((a) => a.status), [AttachmentStatus.finished, AttachmentStatus.failed]);
    });
  });

  group('messageFromReceiveSession', () {
    test('maps an incoming text message as done', () {
      final message = messageFromReceiveSession(_receive(SessionStatus.waiting, [_receiving(_file('t', type: FileType.text, preview: 'Hello'))]));
      expect(message.kind, MessageKind.text);
      expect(message.text, 'Hello');
      expect(message.state, MessageState.done);
      expect(message.direction, MessageDirection.incoming);
    });

    test('maps the saved paths of finished files', () {
      final message = messageFromReceiveSession(
        _receive(SessionStatus.finished, [_receiving(_file('a'), desiredName: 'a (1).jpg', path: '/downloads/a (1).jpg'), _receiving(_file('b'))]),
      );
      expect(message.state, MessageState.partial);
      expect(message.attachments.first.fileName, 'a (1).jpg');
      expect(message.attachments.first.path, '/downloads/a (1).jpg');
      expect(message.attachments.map((a) => a.status), [AttachmentStatus.finished, AttachmentStatus.skipped]);
    });

    test('anonymous senders are grouped by IP', () {
      final message = messageFromReceiveSession(
        _receive(SessionStatus.waiting, [_receiving(_file('a'))], sender: _device(fingerprint: '', ip: '10.0.0.5')),
      );
      expect(message.peerKey, 'ip:10.0.0.5');
    });
  });

  group('ChatRecorder', () {
    late RefenaContainer ref;
    late ChatRecorder recorder;

    setUp(() {
      ref = RefenaContainer();
      recorder = ChatRecorder(() => ref);
    });

    List<ChatMessage> messages() => ref.read(conversationProvider).messagesOf('peer');

    test('records one message per send session and updates its state', () {
      final waiting = _send(SessionStatus.waiting, [_sending(_file('a'))]);
      final sending = _send(SessionStatus.sending, [_sending(_file('a'), token: 't')]);
      final finished = _send(SessionStatus.finished, [_sending(_file('a'), token: 't')]);

      recorder.onSendSessionsChanged({}, {'s1': waiting});
      recorder.onSendSessionsChanged({'s1': waiting}, {'s1': sending});
      recorder.onSendSessionsChanged({'s1': sending}, {'s1': finished});
      recorder.onSendSessionsChanged({'s1': finished}, {});

      expect(messages(), hasLength(1));
      expect(messages().single.state, MessageState.done);
      expect(ref.read(conversationProvider).conversations['peer']!.alias, 'Nice Banana');
    });

    test('a send session closed while waiting is canceled', () {
      final waiting = _send(SessionStatus.waiting, [_sending(_file('a'))]);
      recorder.onSendSessionsChanged({}, {'s1': waiting});
      recorder.onSendSessionsChanged({'s1': waiting}, {});
      expect(messages().single.state, MessageState.canceled);
    });

    test('a receive request closed while waiting is declined', () {
      final waiting = _receive(SessionStatus.waiting, [_receiving(_file('a'))]);
      recorder.onReceiveSessionChanged(null, waiting);
      expect(messages().single.state, MessageState.waitingAccept);
      expect(ref.read(conversationProvider).conversations['peer']!.unreadCount, 1);
      expect(ref.read(conversationProvider).conversations['peer']!.alias, 'My Phone');

      recorder.onReceiveSessionChanged(waiting, null);
      expect(messages().single.state, MessageState.declined);
    });

    test('a finished receive session keeps its final state when closed', () {
      final waiting = _receive(SessionStatus.waiting, [_receiving(_file('a'))]);
      final finished = _receive(SessionStatus.finished, [_receiving(_file('a'), desiredName: 'a.jpg', path: '/downloads/a.jpg')]);
      recorder.onReceiveSessionChanged(null, waiting);
      recorder.onReceiveSessionChanged(waiting, finished);
      recorder.onReceiveSessionChanged(finished, null);
      expect(messages().single.state, MessageState.done);
      expect(messages().single.attachments.single.path, '/downloads/a.jpg');
    });

    test('a failed file retried by the sender updates the message', () {
      final file = _file('a');
      final failed = _receive(SessionStatus.finishedWithErrors, [_receiving(file, desiredName: 'a.jpg', error: 'checksum')]);
      final retrying = _receive(SessionStatus.sending, [_receiving(file, desiredName: 'a.jpg')]);
      final finished = _receive(SessionStatus.finished, [_receiving(file, desiredName: 'a.jpg', path: '/downloads/a.jpg')]);
      recorder.onReceiveSessionChanged(null, failed);
      expect(ref.read(conversationProvider).messagesOf('peer').single.state, MessageState.failed);
      recorder.onReceiveSessionChanged(failed, retrying);
      recorder.onReceiveSessionChanged(retrying, finished);
      expect(ref.read(conversationProvider).messagesOf('peer').single.state, MessageState.done);
    });

    test('an open conversation does not count unread messages', () {
      ref.redux(conversationProvider).dispatch(OpenConversationAction('peer'));
      recorder.onReceiveSessionChanged(null, _receive(SessionStatus.waiting, [_receiving(_file('t', type: FileType.text, preview: 'Hi'))]));
      expect(ref.read(conversationProvider).conversations['peer']!.unreadCount, 0);
    });
  });
}
