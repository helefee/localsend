import 'dart:async';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Sends a text message from the chat. See [sendFilesFromChat].
Future<void> sendTextFromChat(Ref ref, Device target, String text) {
  return sendFilesFromChat(ref, target, [createMessageCrossFile(text)]);
}

/// Sends [files] to [target] as a background session, so no send or progress page is opened:
/// the chat shows the state of the session.
/// Text and files are always sent as separate sessions, so stock LocalSend
/// receivers show the text as a message and not as a .txt file.
///
/// The session is closed once it has ended; its final state is kept in the chat history.
Future<void> sendFilesFromChat(Ref ref, Device target, List<CrossFile> files) async {
  if (files.isEmpty) {
    return;
  }
  final notifier = ref.notifier(sendProvider);
  final before = ref.read(sendProvider).keys.toSet();
  // The session is added synchronously, before the first await in [startSession].
  final future = notifier.startSession(target: target, files: files, background: true);
  final sessionId = ref.read(sendProvider).keys.firstWhereOrNull((id) => !before.contains(id));
  try {
    await future;
  } finally {
    final session = sessionId == null ? null : ref.read(sendProvider)[sessionId];
    if (session != null && session.status != SessionStatus.waiting && session.status != SessionStatus.sending) {
      notifier.closeSession(session.sessionId);
    }
  }
}

/// Outgoing messages in these states can be sent again.
const _resendableStates = {MessageState.failed, MessageState.partial, MessageState.canceled, MessageState.declined, MessageState.busy};

/// Whether [message] can be sent again (see [resendMessage]).
bool canResend(ChatMessage message) {
  if (message.direction != MessageDirection.outgoing || !_resendableStates.contains(message.state)) {
    return false;
  }
  return _resendCandidates(message).isNotEmpty;
}

/// The files to send again: the failed ones of a partially transferred message, otherwise all.
/// Files without a local path (in-memory content) cannot be sent again.
List<CrossFile> _resendCandidates(ChatMessage message) {
  if (message.kind == MessageKind.text) {
    final text = message.text;
    return text == null || text.isEmpty ? const [] : [createMessageCrossFile(text)];
  }
  final attachments = message.state == MessageState.partial
      ? message.attachments.where((a) => a.status == AttachmentStatus.failed)
      : message.attachments;
  return [
    for (final a in attachments)
      if (a.path != null)
        CrossFile(
          name: a.fileName,
          fileType: a.fileType,
          size: a.size,
          thumbnail: null,
          asset: null,
          path: a.path,
          bytes: null,
          lastModified: null,
          lastAccessed: null,
        ),
  ];
}

/// The files of [message] that can be sent again and still exist.
/// Content URIs (Android) cannot be checked upfront, sending them fails if the permission is gone.
@visibleForTesting
List<CrossFile> resendableFiles(ChatMessage message, {bool Function(String path)? exists}) {
  final fileExists = exists ?? (path) => File(path).existsSync();
  return _resendCandidates(message).where((f) {
    final path = f.path;
    return path == null || path.startsWith('content://') || fileExists(path);
  }).toList();
}

/// Sends the files of [message] again to [target] as a new message.
/// The new session runs in the background. Returns false if none of the files exists anymore.
bool resendMessage(Ref ref, Device target, ChatMessage message) {
  final files = resendableFiles(message);
  if (files.isEmpty) {
    return false;
  }
  unawaited(sendFilesFromChat(ref, target, files));
  return true;
}

/// Whether [file] is a message created with [createMessageCrossFile].
bool isMessageCrossFile(CrossFile file) => file.fileType == FileType.text && file.path == null && file.bytes != null;

/// Sends a mixed selection (e.g. shared by another app): every message as its own text message,
/// then all files together. One after another, because the receiver accepts one session at a time.
Future<void> sendSelectionFromChat(Ref ref, Device target, List<CrossFile> selection) async {
  for (final message in selection.where(isMessageCrossFile)) {
    await sendFilesFromChat(ref, target, [message]);
  }
  await sendFilesFromChat(ref, target, selection.whereNot(isMessageCrossFile).toList());
}
