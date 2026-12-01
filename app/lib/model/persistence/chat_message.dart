import 'package:dart_mappable/dart_mappable.dart';
import 'package:localsend_isolates/model/file_type.dart';

part 'chat_message.mapper.dart';

/// Whether a message was sent by this device or received from the peer.
@MappableEnum(defaultValue: MessageDirection.incoming)
enum MessageDirection {
  outgoing,
  incoming,
}

@MappableEnum(defaultValue: MessageKind.files)
enum MessageKind {
  /// A text message ("message request" of the LocalSend protocol).
  text,

  /// One transfer session with one or more files.
  files,
}

/// The lifecycle of a message.
/// One message corresponds to one send or receive session.
@MappableEnum(defaultValue: MessageState.failed)
enum MessageState {
  /// Waiting for the receiver to accept or decline (includes hashing on the sender side).
  waitingAccept,

  /// Files are being transferred.
  transferring,

  /// Everything has been transferred.
  done,

  /// The session ended, but not every file has been transferred (skipped or failed).
  partial,

  /// The receiver declined the request.
  declined,

  /// The receiver was busy with another session.
  busy,

  /// The session was canceled by one of both sides.
  canceled,

  /// The session failed (e.g. the peer could not be reached).
  failed,

  /// An incoming request that has not been answered before it ended
  /// (e.g. the sender gave up or the app was closed).
  expired,
  ;

  bool get isFinal => this != waitingAccept && this != transferring;
}

/// The final status of one file of a finished session.
@MappableEnum(defaultValue: AttachmentStatus.failed)
enum AttachmentStatus {
  finished,
  skipped,
  failed,
}

@MappableClass()
class ChatAttachment with ChatAttachmentMappable {
  /// The file id of the session ([FileDto.id]).
  final String fileId;
  final String fileName;
  final FileType fileType;
  final int size;

  /// Outgoing: the local path of the sent file (null for in-memory content).
  /// Incoming: the path the file has been saved to (null until received).
  final String? path;
  final bool savedToGallery;

  /// The final status of this file. Null while the session is running,
  /// the live status is tracked in the fileTransferProvider.
  final AttachmentStatus? status;

  const ChatAttachment({
    required this.fileId,
    required this.fileName,
    required this.fileType,
    required this.size,
    required this.path,
    required this.savedToGallery,
    required this.status,
  });
}

/// A single entry in the timeline of a conversation.
@MappableClass()
class ChatMessage with ChatMessageMappable {
  /// Unique id of the message. For transfers, this is the local session id.
  final String id;

  /// The key of the conversation this message belongs to. See [peerKeyOf].
  final String peerKey;

  final MessageDirection direction;
  final MessageKind kind;

  /// The content of a [MessageKind.text] message.
  final String? text;

  final List<ChatAttachment> attachments;

  /// The session id of the transfer (send or receive session).
  final String? sessionId;

  final MessageState state;
  final String? errorMessage;

  /// Creation time in UTC.
  final DateTime timestamp;

  /// The alias of the sender, only set for messages imported from the old receive history
  /// that could not be assigned to a device (see [legacyPeerKey]).
  final String? senderAlias;

  const ChatMessage({
    required this.id,
    required this.peerKey,
    required this.direction,
    required this.kind,
    required this.text,
    required this.attachments,
    required this.sessionId,
    required this.state,
    required this.errorMessage,
    required this.timestamp,
    this.senderAlias,
  });

  int get totalSize => attachments.fold(0, (sum, a) => sum + a.size);

  static const fromJson = ChatMessageMapper.fromJson;
}

/// The conversation of received files and messages imported from the old receive history
/// whose sender could not be matched to a favorite device.
const legacyPeerKey = 'legacy:receive-history';

/// The key identifying a peer across sessions.
/// The fingerprint is stable while alias and IP may change.
/// Peers without fingerprint (e.g. a browser uploading via the receive link) are grouped by IP.
String peerKeyOf({required String fingerprint, required String? ip}) {
  if (fingerprint.isNotEmpty) {
    return fingerprint;
  }
  return 'ip:${ip ?? 'unknown'}';
}
