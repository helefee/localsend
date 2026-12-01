import 'package:localsend_app/model/persistence/chat_message.dart';
import 'package:localsend_app/model/state/send/send_session_state.dart';
import 'package:localsend_app/model/state/server/receive_session_state.dart';
import 'package:localsend_app/provider/chat/conversation_provider.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/util/favorites.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/model/session_status.dart';
import 'package:logging/logging.dart';
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('ChatRecorder');

/// Records send and receive sessions as chat messages.
///
/// It observes the session state of [SendNotifier] and [ServerService]
/// and writes a message whenever the [MessageState] of a session changes.
/// The transfer logic itself is not affected: errors are only logged.
class ChatRecorder {
  final Ref Function() _ref;

  /// session id -> last recorded state
  final _recorded = <String, MessageState>{};

  ChatRecorder(this._ref);

  /// Called with the previous and the new state of the send provider.
  void onSendSessionsChanged(Map<String, SendSessionState> prev, Map<String, SendSessionState> next) {
    if (identical(prev, next)) {
      return;
    }
    try {
      for (final session in next.values) {
        final previous = prev[session.sessionId];
        if (identical(previous, session)) {
          continue;
        }
        recordSendSession(session);
      }
      for (final removed in prev.keys.where((id) => !next.containsKey(id))) {
        final last = _recorded.remove(removed);
        if (last != null && !last.isFinal) {
          // Closed before reaching a final state, e.g. canceled by the user.
          _record(
            peer: _peerOfSend(prev[removed]!),
            message: messageFromSendSession(prev[removed]!, overrideState: MessageState.canceled),
          );
        }
      }
    } catch (e, st) {
      _logger.warning('Could not record send session', e, st);
    }
  }

  /// Records [session] if its message state changed.
  /// Called directly before a session is removed silently (background sessions).
  void recordSendSession(SendSessionState session, {MessageState? overrideState}) {
    try {
      final message = messageFromSendSession(session, overrideState: overrideState);
      if (_recorded[session.sessionId] == message.state) {
        return;
      }
      _recorded[session.sessionId] = message.state;
      _record(peer: _peerOfSend(session), message: message);
    } catch (e, st) {
      _logger.warning('Could not record send session', e, st);
    }
  }

  /// Called with the previous and the new receive session of the server.
  void onReceiveSessionChanged(ReceiveSessionState? prev, ReceiveSessionState? next) {
    if (identical(prev, next)) {
      return;
    }
    try {
      if (prev != null && prev.sessionId != next?.sessionId) {
        final last = _recorded.remove(prev.sessionId);
        if (last != null && !last.isFinal) {
          // Closed while waiting: declined by the user. Closed while sending: canceled.
          _record(
            peer: _peerOfReceive(prev),
            message: messageFromReceiveSession(
              prev,
              overrideState: last == MessageState.waitingAccept ? MessageState.declined : MessageState.canceled,
            ),
          );
        }
      }
      if (next != null) {
        final message = messageFromReceiveSession(next);
        if (_recorded[next.sessionId] == message.state) {
          return;
        }
        final last = _recorded[next.sessionId];
        if (last != null && last.isFinal && !_isRetry(last, next)) {
          return;
        }
        _recorded[next.sessionId] = message.state;
        _record(peer: _peerOfReceive(next), message: message);
      }
    } catch (e, st) {
      _logger.warning('Could not record receive session', e, st);
    }
  }

  /// The sender may retry failed files while the session is still open.
  static bool _isRetry(MessageState last, ReceiveSessionState next) {
    const retryable = {MessageState.partial, MessageState.failed};
    const retryStates = {SessionStatus.sending, SessionStatus.finished, SessionStatus.finishedWithErrors};
    return retryable.contains(last) && retryStates.contains(next.status);
  }

  ChatPeer _peerOfSend(SendSessionState session) {
    String? favoriteAlias;
    try {
      favoriteAlias = _ref().read(favoritesProvider).findDevice(session.target)?.alias;
    } catch (e) {
      // The favorites are optional for the alias.
      _logger.warning('Could not read favorites', e);
    }
    return ChatPeer.fromDevice(session.target, alias: favoriteAlias);
  }

  ChatPeer _peerOfReceive(ReceiveSessionState session) {
    return ChatPeer.fromDevice(session.sender, alias: session.senderAlias);
  }

  void _record({required ChatPeer peer, required ChatMessage message}) {
    _ref().redux(conversationProvider).dispatch(RecordMessageAction(peer: peer, message: message));
  }
}

/// Maps a send session to a chat message.
ChatMessage messageFromSendSession(SendSessionState session, {MessageState? overrideState, DateTime? now}) {
  final files = session.files.values.toList();
  final isText = files.length == 1 && files.first.file.fileType == FileType.text && files.first.file.preview != null;
  final accepted = files.any((f) => f.token != null);
  final state = overrideState ?? _sendState(session, isText: isText);

  return ChatMessage(
    id: session.sessionId,
    peerKey: peerKeyOf(fingerprint: session.target.fingerprint, ip: session.target.ip),
    direction: MessageDirection.outgoing,
    kind: isText ? MessageKind.text : MessageKind.files,
    text: isText ? files.first.file.preview : null,
    attachments: isText
        ? const []
        : [
            for (final f in files)
              ChatAttachment(
                fileId: f.file.id,
                fileName: f.file.fileName,
                fileType: f.file.fileType,
                size: f.file.size,
                path: f.path,
                savedToGallery: false,
                status: !state.isFinal || !accepted
                    ? null
                    : f.token == null
                    ? AttachmentStatus.skipped
                    : f.errorMessage != null || state == MessageState.canceled
                    ? AttachmentStatus.failed
                    : AttachmentStatus.finished,
              ),
          ],
    sessionId: session.sessionId,
    state: state,
    errorMessage: session.errorMessage ?? files.map((f) => f.errorMessage).nonNulls.firstOrNull,
    timestamp: (now ?? DateTime.now()).toUtc(),
  );
}

MessageState _sendState(SendSessionState session, {required bool isText}) {
  final files = session.files.values;
  final accepted = files.any((f) => f.token != null);
  switch (session.status) {
    case SessionStatus.waiting:
      return MessageState.waitingAccept;
    case SessionStatus.sending:
      return MessageState.transferring;
    case SessionStatus.recipientBusy:
      return MessageState.busy;
    case SessionStatus.declined:
    case SessionStatus.tooManyAttempts:
      return MessageState.declined;
    case SessionStatus.canceledBySender:
    case SessionStatus.canceledByReceiver:
      return MessageState.canceled;
    case SessionStatus.finished:
      if (isText) {
        return MessageState.done;
      }
      if (!accepted) {
        // The receiver accepted nothing.
        return MessageState.declined;
      }
      return files.any((f) => f.token == null) ? MessageState.partial : MessageState.done;
    case SessionStatus.finishedWithErrors:
      if (!accepted) {
        // Failed before the transfer, e.g. unreachable.
        return MessageState.failed;
      }
      return files.any((f) => f.token != null && f.errorMessage == null) ? MessageState.partial : MessageState.failed;
  }
}

/// Maps a receive session to a chat message.
ChatMessage messageFromReceiveSession(ReceiveSessionState session, {MessageState? overrideState, DateTime? now}) {
  final text = session.message;
  final isText = text != null;
  final state = overrideState ?? (isText ? MessageState.done : _receiveState(session));
  final files = session.files.values.toList();

  return ChatMessage(
    id: session.sessionId,
    peerKey: peerKeyOf(fingerprint: session.sender.fingerprint, ip: session.sender.ip),
    direction: MessageDirection.incoming,
    kind: isText ? MessageKind.text : MessageKind.files,
    text: text,
    attachments: isText
        ? const []
        : [
            for (final f in files)
              ChatAttachment(
                fileId: f.file.id,
                fileName: f.desiredName ?? f.file.fileName,
                fileType: f.file.fileType,
                size: f.file.size,
                path: f.path,
                savedToGallery: f.savedToGallery,
                status: !state.isFinal || state == MessageState.declined
                    ? null
                    : f.desiredName == null
                    ? AttachmentStatus.skipped
                    : f.path != null || f.savedToGallery
                    ? AttachmentStatus.finished
                    : AttachmentStatus.failed,
              ),
          ],
    sessionId: session.sessionId,
    state: state,
    errorMessage: files.map((f) => f.errorMessage).nonNulls.firstOrNull,
    timestamp: (now ?? DateTime.now()).toUtc(),
  );
}

MessageState _receiveState(ReceiveSessionState session) {
  final files = session.files.values;
  switch (session.status) {
    case SessionStatus.waiting:
      return MessageState.waitingAccept;
    case SessionStatus.sending:
      return MessageState.transferring;
    case SessionStatus.recipientBusy:
      return MessageState.busy;
    case SessionStatus.declined:
    case SessionStatus.tooManyAttempts:
      return MessageState.declined;
    case SessionStatus.canceledBySender:
    case SessionStatus.canceledByReceiver:
      return MessageState.canceled;
    case SessionStatus.finished:
      return files.any((f) => f.desiredName == null) ? MessageState.partial : MessageState.done;
    case SessionStatus.finishedWithErrors:
      return files.any((f) => f.path != null || f.savedToGallery) ? MessageState.partial : MessageState.failed;
  }
}
