import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/provider/chat/chat_send.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:test/test.dart';

ChatAttachment _attachment(String name, {AttachmentStatus? status, String? path}) => ChatAttachment(
  fileId: name,
  fileName: name,
  fileType: FileType.image,
  size: 10,
  path: path ?? '/pictures/$name',
  savedToGallery: false,
  status: status,
);

ChatMessage _message(MessageState state, {MessageDirection direction = MessageDirection.outgoing, List<ChatAttachment>? attachments, String? text}) =>
    ChatMessage(
      id: 'm',
      peerKey: 'peer',
      direction: direction,
      kind: text != null ? MessageKind.text : MessageKind.files,
      text: text,
      attachments: attachments ?? const [],
      sessionId: 'm',
      state: state,
      errorMessage: null,
      timestamp: DateTime.utc(2026),
    );

void main() {
  bool exists(String path) => !path.contains('deleted');

  test('a failed message is sent again with all files', () {
    final message = _message(MessageState.failed, attachments: [_attachment('a.jpg'), _attachment('b.jpg')]);
    expect(canResend(message), isTrue);
    expect(resendableFiles(message, exists: exists).map((f) => f.name), ['a.jpg', 'b.jpg']);
  });

  test('a partial message is sent again with the failed files only', () {
    final message = _message(
      MessageState.partial,
      attachments: [
        _attachment('a.jpg', status: AttachmentStatus.finished),
        _attachment('b.jpg', status: AttachmentStatus.failed),
        _attachment('c.jpg', status: AttachmentStatus.skipped),
      ],
    );
    expect(resendableFiles(message, exists: exists).map((f) => f.name), ['b.jpg']);
  });

  test('a partial message whose receiver skipped files cannot be sent again', () {
    final message = _message(
      MessageState.partial,
      attachments: [
        _attachment('a.jpg', status: AttachmentStatus.finished),
        _attachment('b.jpg', status: AttachmentStatus.skipped),
      ],
    );
    expect(canResend(message), isFalse);
  });

  test('a text message is sent again as text', () {
    final files = resendableFiles(_message(MessageState.declined, text: 'Hi'), exists: exists);
    expect(files.single.fileType, FileType.text);
    expect(files.single.bytes, 'Hi'.codeUnits);
  });

  test('deleted files are left out, content URIs are kept', () {
    final message = _message(
      MessageState.canceled,
      attachments: [
        _attachment('a.jpg', path: '/deleted/a.jpg'),
        _attachment('b.jpg', path: 'content://media/b.jpg'),
      ],
    );
    expect(resendableFiles(message, exists: exists).map((f) => f.name), ['b.jpg']);
  });

  test('received, successful or running messages cannot be sent again', () {
    expect(canResend(_message(MessageState.failed, direction: MessageDirection.incoming, attachments: [_attachment('a.jpg')])), isFalse);
    expect(canResend(_message(MessageState.done, attachments: [_attachment('a.jpg')])), isFalse);
    expect(canResend(_message(MessageState.transferring, attachments: [_attachment('a.jpg')])), isFalse);
  });
}
