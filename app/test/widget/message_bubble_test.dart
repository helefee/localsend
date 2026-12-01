import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/widget/chat/message_bubble.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:system_date_time_format/system_date_time_format.dart';

ChatMessage _message({
  required MessageDirection direction,
  required MessageKind kind,
  required MessageState state,
  String? text,
  List<ChatAttachment> attachments = const [],
}) => ChatMessage(
  id: 'id',
  peerKey: 'peer',
  direction: direction,
  kind: kind,
  text: text,
  attachments: attachments,
  sessionId: 'session',
  state: state,
  errorMessage: null,
  timestamp: DateTime.utc(2026, 12, 1, 12),
);

ChatAttachment _attachment(String name, {AttachmentStatus? status, String? path}) => ChatAttachment(
  fileId: name,
  fileName: name,
  fileType: FileType.image,
  size: 2048,
  path: path,
  savedToGallery: false,
  status: status,
);

Future<void> _pump(WidgetTester tester, ChatMessage message, {String? waitingRequestId, Set<String> cancelable = const {}, Device? device}) async {
  const channel = MethodChannel('system_date_time_format');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    return switch (call.method) {
      'getDateFormat' => 'dd/MM/y',
      'getTimeFormat' => 'HH:mm',
      _ => null,
    };
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  // A new scope, so the overrides apply when called twice in a test.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    RefenaScope(
      overrides: [
        waitingRequestIdProvider.overrideWithBuilder((ref) => waitingRequestId),
        cancelableSessionsProvider.overrideWithBuilder((ref) => cancelable),
      ],
      child: SDTFScope(
        child: MaterialApp(
          home: Scaffold(
            body: MessageBubble(message: message, device: device),
          ),
        ),
      ),
    ),
  );
  // The progress bar of a running transfer animates, so pumpAndSettle would never finish.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(() => LocaleSettings.setLocale(AppLocale.en));

  testWidgets('outgoing text is aligned to the end without a state label', (tester) async {
    await _pump(tester, _message(direction: MessageDirection.outgoing, kind: MessageKind.text, state: MessageState.done, text: 'Hello 你好'));
    expect(find.text('Hello 你好'), findsOneWidget);
    expect(find.text(t.chatPage.state.done), findsNothing);
    final align = tester.widget<Align>(find.byType(Align).first);
    expect(align.alignment, AlignmentDirectional.centerEnd);
  });

  testWidgets('a running transfer shows its files and a progress bar', (tester) async {
    await _pump(
      tester,
      _message(
        direction: MessageDirection.incoming,
        kind: MessageKind.files,
        state: MessageState.transferring,
        attachments: [_attachment('a.jpg'), _attachment('b.jpg')],
      ),
    );
    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text('b.jpg'), findsOneWidget);
    expect(find.text(t.chatPage.fileCount(count: 2)), findsOneWidget);
    expect(find.text(t.chatPage.state.transferring), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
  });

  testWidgets('a finished transfer has no progress bar', (tester) async {
    await _pump(
      tester,
      _message(
        direction: MessageDirection.outgoing,
        kind: MessageKind.files,
        state: MessageState.partial,
        attachments: [
          _attachment('a.jpg', status: AttachmentStatus.finished),
          _attachment('b.jpg', status: AttachmentStatus.skipped),
        ],
      ),
    );
    expect(find.text(t.chatPage.state.partial), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('a waiting incoming request can be answered in the bubble', (tester) async {
    await _pump(
      tester,
      _message(direction: MessageDirection.incoming, kind: MessageKind.files, state: MessageState.waitingAccept, attachments: [_attachment('a.jpg')]),
      waitingRequestId: 'session',
    );
    expect(find.text(t.general.accept), findsOneWidget);
    expect(find.text(t.general.decline), findsOneWidget);
    expect(find.text(t.chatPage.state.waitingForYou), findsOneWidget);
  });

  testWidgets('no buttons once the request is no longer waiting on the server', (tester) async {
    await _pump(
      tester,
      _message(direction: MessageDirection.incoming, kind: MessageKind.files, state: MessageState.waitingAccept, attachments: [_attachment('a.jpg')]),
    );
    expect(find.text(t.general.accept), findsNothing);
    expect(find.text(t.general.decline), findsNothing);
  });

  testWidgets('a running transfer can be canceled while its session is live', (tester) async {
    final message = _message(
      direction: MessageDirection.outgoing,
      kind: MessageKind.files,
      state: MessageState.transferring,
      attachments: [_attachment('a.jpg')],
    );
    await _pump(tester, message, cancelable: {'session'});
    expect(find.text(t.general.cancel), findsOneWidget);

    await _pump(tester, message);
    expect(find.text(t.general.cancel), findsNothing);
  });

  testWidgets('a failed outgoing message can be sent again when the device is nearby', (tester) async {
    final message = _message(
      direction: MessageDirection.outgoing,
      kind: MessageKind.files,
      state: MessageState.failed,
      attachments: [_attachment('a.jpg', status: AttachmentStatus.failed, path: '/pictures/a.jpg')],
    );
    await _pump(tester, message, device: Device.empty);
    expect(find.text(t.chatPage.resend), findsOneWidget);
    expect(tester.widget<TextButton>(find.byWidgetPredicate((w) => w is TextButton)).onPressed, isNotNull);

    await _pump(tester, message);
    expect(tester.widget<TextButton>(find.byWidgetPredicate((w) => w is TextButton)).onPressed, isNull, reason: 'device not nearby');
  });

  testWidgets('a received message cannot be sent again', (tester) async {
    await _pump(
      tester,
      _message(
        direction: MessageDirection.incoming,
        kind: MessageKind.files,
        state: MessageState.failed,
        attachments: [_attachment('a.jpg', status: AttachmentStatus.failed, path: '/downloads/a.jpg')],
      ),
      device: Device.empty,
    );
    expect(find.text(t.chatPage.resend), findsNothing);
  });

  testWidgets('an imported message shows the alias of its sender', (tester) async {
    await _pump(
      tester,
      _message(direction: MessageDirection.incoming, kind: MessageKind.text, state: MessageState.done, text: 'Hi').copyWith(senderAlias: 'Old Phone'),
    );
    expect(find.text('Old Phone'), findsOneWidget);
  });
}
