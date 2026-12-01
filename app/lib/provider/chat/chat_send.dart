import 'package:collection/collection.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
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
