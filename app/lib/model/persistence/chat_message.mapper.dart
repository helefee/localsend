// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'chat_message.dart';

class MessageDirectionMapper extends EnumMapper<MessageDirection> {
  MessageDirectionMapper._();

  static MessageDirectionMapper? _instance;
  static MessageDirectionMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = MessageDirectionMapper._());
    }
    return _instance!;
  }

  static MessageDirection fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  MessageDirection decode(dynamic value) {
    switch (value) {
      case r'outgoing':
        return MessageDirection.outgoing;
      case r'incoming':
        return MessageDirection.incoming;
      default:
        return MessageDirection.values[1];
    }
  }

  @override
  dynamic encode(MessageDirection self) {
    switch (self) {
      case MessageDirection.outgoing:
        return r'outgoing';
      case MessageDirection.incoming:
        return r'incoming';
    }
  }
}

extension MessageDirectionMapperExtension on MessageDirection {
  String toValue() {
    MessageDirectionMapper.ensureInitialized();
    return MapperContainer.globals.toValue<MessageDirection>(this) as String;
  }
}

class MessageKindMapper extends EnumMapper<MessageKind> {
  MessageKindMapper._();

  static MessageKindMapper? _instance;
  static MessageKindMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = MessageKindMapper._());
    }
    return _instance!;
  }

  static MessageKind fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  MessageKind decode(dynamic value) {
    switch (value) {
      case r'text':
        return MessageKind.text;
      case r'files':
        return MessageKind.files;
      default:
        return MessageKind.values[1];
    }
  }

  @override
  dynamic encode(MessageKind self) {
    switch (self) {
      case MessageKind.text:
        return r'text';
      case MessageKind.files:
        return r'files';
    }
  }
}

extension MessageKindMapperExtension on MessageKind {
  String toValue() {
    MessageKindMapper.ensureInitialized();
    return MapperContainer.globals.toValue<MessageKind>(this) as String;
  }
}

class MessageStateMapper extends EnumMapper<MessageState> {
  MessageStateMapper._();

  static MessageStateMapper? _instance;
  static MessageStateMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = MessageStateMapper._());
    }
    return _instance!;
  }

  static MessageState fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  MessageState decode(dynamic value) {
    switch (value) {
      case r'waitingAccept':
        return MessageState.waitingAccept;
      case r'transferring':
        return MessageState.transferring;
      case r'done':
        return MessageState.done;
      case r'partial':
        return MessageState.partial;
      case r'declined':
        return MessageState.declined;
      case r'busy':
        return MessageState.busy;
      case r'canceled':
        return MessageState.canceled;
      case r'failed':
        return MessageState.failed;
      case r'expired':
        return MessageState.expired;
      default:
        return MessageState.values[7];
    }
  }

  @override
  dynamic encode(MessageState self) {
    switch (self) {
      case MessageState.waitingAccept:
        return r'waitingAccept';
      case MessageState.transferring:
        return r'transferring';
      case MessageState.done:
        return r'done';
      case MessageState.partial:
        return r'partial';
      case MessageState.declined:
        return r'declined';
      case MessageState.busy:
        return r'busy';
      case MessageState.canceled:
        return r'canceled';
      case MessageState.failed:
        return r'failed';
      case MessageState.expired:
        return r'expired';
    }
  }
}

extension MessageStateMapperExtension on MessageState {
  String toValue() {
    MessageStateMapper.ensureInitialized();
    return MapperContainer.globals.toValue<MessageState>(this) as String;
  }
}

class AttachmentStatusMapper extends EnumMapper<AttachmentStatus> {
  AttachmentStatusMapper._();

  static AttachmentStatusMapper? _instance;
  static AttachmentStatusMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = AttachmentStatusMapper._());
    }
    return _instance!;
  }

  static AttachmentStatus fromValue(dynamic value) {
    ensureInitialized();
    return MapperContainer.globals.fromValue(value);
  }

  @override
  AttachmentStatus decode(dynamic value) {
    switch (value) {
      case r'finished':
        return AttachmentStatus.finished;
      case r'skipped':
        return AttachmentStatus.skipped;
      case r'failed':
        return AttachmentStatus.failed;
      default:
        return AttachmentStatus.values[2];
    }
  }

  @override
  dynamic encode(AttachmentStatus self) {
    switch (self) {
      case AttachmentStatus.finished:
        return r'finished';
      case AttachmentStatus.skipped:
        return r'skipped';
      case AttachmentStatus.failed:
        return r'failed';
    }
  }
}

extension AttachmentStatusMapperExtension on AttachmentStatus {
  String toValue() {
    AttachmentStatusMapper.ensureInitialized();
    return MapperContainer.globals.toValue<AttachmentStatus>(this) as String;
  }
}

class ChatAttachmentMapper extends ClassMapperBase<ChatAttachment> {
  ChatAttachmentMapper._();

  static ChatAttachmentMapper? _instance;
  static ChatAttachmentMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = ChatAttachmentMapper._());
      FileTypeMapper.ensureInitialized();
      AttachmentStatusMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'ChatAttachment';

  static String _$fileId(ChatAttachment v) => v.fileId;
  static const Field<ChatAttachment, String> _f$fileId = Field(
    'fileId',
    _$fileId,
  );
  static String _$fileName(ChatAttachment v) => v.fileName;
  static const Field<ChatAttachment, String> _f$fileName = Field(
    'fileName',
    _$fileName,
  );
  static FileType _$fileType(ChatAttachment v) => v.fileType;
  static const Field<ChatAttachment, FileType> _f$fileType = Field(
    'fileType',
    _$fileType,
  );
  static int _$size(ChatAttachment v) => v.size;
  static const Field<ChatAttachment, int> _f$size = Field('size', _$size);
  static String? _$path(ChatAttachment v) => v.path;
  static const Field<ChatAttachment, String> _f$path = Field('path', _$path);
  static bool _$savedToGallery(ChatAttachment v) => v.savedToGallery;
  static const Field<ChatAttachment, bool> _f$savedToGallery = Field(
    'savedToGallery',
    _$savedToGallery,
  );
  static AttachmentStatus? _$status(ChatAttachment v) => v.status;
  static const Field<ChatAttachment, AttachmentStatus> _f$status = Field(
    'status',
    _$status,
  );

  @override
  final MappableFields<ChatAttachment> fields = const {
    #fileId: _f$fileId,
    #fileName: _f$fileName,
    #fileType: _f$fileType,
    #size: _f$size,
    #path: _f$path,
    #savedToGallery: _f$savedToGallery,
    #status: _f$status,
  };

  static ChatAttachment _instantiate(DecodingData data) {
    return ChatAttachment(
      fileId: data.dec(_f$fileId),
      fileName: data.dec(_f$fileName),
      fileType: data.dec(_f$fileType),
      size: data.dec(_f$size),
      path: data.dec(_f$path),
      savedToGallery: data.dec(_f$savedToGallery),
      status: data.dec(_f$status),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static ChatAttachment fromJson(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<ChatAttachment>(map);
  }

  static ChatAttachment deserialize(String json) {
    return ensureInitialized().decodeJson<ChatAttachment>(json);
  }
}

mixin ChatAttachmentMappable {
  String serialize() {
    return ChatAttachmentMapper.ensureInitialized().encodeJson<ChatAttachment>(
      this as ChatAttachment,
    );
  }

  Map<String, dynamic> toJson() {
    return ChatAttachmentMapper.ensureInitialized().encodeMap<ChatAttachment>(
      this as ChatAttachment,
    );
  }

  ChatAttachmentCopyWith<ChatAttachment, ChatAttachment, ChatAttachment>
  get copyWith => _ChatAttachmentCopyWithImpl<ChatAttachment, ChatAttachment>(
    this as ChatAttachment,
    $identity,
    $identity,
  );
  @override
  String toString() {
    return ChatAttachmentMapper.ensureInitialized().stringifyValue(
      this as ChatAttachment,
    );
  }

  @override
  bool operator ==(Object other) {
    return ChatAttachmentMapper.ensureInitialized().equalsValue(
      this as ChatAttachment,
      other,
    );
  }

  @override
  int get hashCode {
    return ChatAttachmentMapper.ensureInitialized().hashValue(
      this as ChatAttachment,
    );
  }
}

extension ChatAttachmentValueCopy<$R, $Out>
    on ObjectCopyWith<$R, ChatAttachment, $Out> {
  ChatAttachmentCopyWith<$R, ChatAttachment, $Out> get $asChatAttachment =>
      $base.as((v, t, t2) => _ChatAttachmentCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class ChatAttachmentCopyWith<$R, $In extends ChatAttachment, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    String? fileId,
    String? fileName,
    FileType? fileType,
    int? size,
    String? path,
    bool? savedToGallery,
    AttachmentStatus? status,
  });
  ChatAttachmentCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  );
}

class _ChatAttachmentCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, ChatAttachment, $Out>
    implements ChatAttachmentCopyWith<$R, ChatAttachment, $Out> {
  _ChatAttachmentCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<ChatAttachment> $mapper =
      ChatAttachmentMapper.ensureInitialized();
  @override
  $R call({
    String? fileId,
    String? fileName,
    FileType? fileType,
    int? size,
    Object? path = $none,
    bool? savedToGallery,
    Object? status = $none,
  }) => $apply(
    FieldCopyWithData({
      if (fileId != null) #fileId: fileId,
      if (fileName != null) #fileName: fileName,
      if (fileType != null) #fileType: fileType,
      if (size != null) #size: size,
      if (path != $none) #path: path,
      if (savedToGallery != null) #savedToGallery: savedToGallery,
      if (status != $none) #status: status,
    }),
  );
  @override
  ChatAttachment $make(CopyWithData data) => ChatAttachment(
    fileId: data.get(#fileId, or: $value.fileId),
    fileName: data.get(#fileName, or: $value.fileName),
    fileType: data.get(#fileType, or: $value.fileType),
    size: data.get(#size, or: $value.size),
    path: data.get(#path, or: $value.path),
    savedToGallery: data.get(#savedToGallery, or: $value.savedToGallery),
    status: data.get(#status, or: $value.status),
  );

  @override
  ChatAttachmentCopyWith<$R2, ChatAttachment, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _ChatAttachmentCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

class ChatMessageMapper extends ClassMapperBase<ChatMessage> {
  ChatMessageMapper._();

  static ChatMessageMapper? _instance;
  static ChatMessageMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = ChatMessageMapper._());
      MessageDirectionMapper.ensureInitialized();
      MessageKindMapper.ensureInitialized();
      ChatAttachmentMapper.ensureInitialized();
      MessageStateMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'ChatMessage';

  static String _$id(ChatMessage v) => v.id;
  static const Field<ChatMessage, String> _f$id = Field('id', _$id);
  static String _$peerKey(ChatMessage v) => v.peerKey;
  static const Field<ChatMessage, String> _f$peerKey = Field(
    'peerKey',
    _$peerKey,
  );
  static MessageDirection _$direction(ChatMessage v) => v.direction;
  static const Field<ChatMessage, MessageDirection> _f$direction = Field(
    'direction',
    _$direction,
  );
  static MessageKind _$kind(ChatMessage v) => v.kind;
  static const Field<ChatMessage, MessageKind> _f$kind = Field('kind', _$kind);
  static String? _$text(ChatMessage v) => v.text;
  static const Field<ChatMessage, String> _f$text = Field('text', _$text);
  static List<ChatAttachment> _$attachments(ChatMessage v) => v.attachments;
  static const Field<ChatMessage, List<ChatAttachment>> _f$attachments = Field(
    'attachments',
    _$attachments,
  );
  static String? _$sessionId(ChatMessage v) => v.sessionId;
  static const Field<ChatMessage, String> _f$sessionId = Field(
    'sessionId',
    _$sessionId,
  );
  static MessageState _$state(ChatMessage v) => v.state;
  static const Field<ChatMessage, MessageState> _f$state = Field(
    'state',
    _$state,
  );
  static String? _$errorMessage(ChatMessage v) => v.errorMessage;
  static const Field<ChatMessage, String> _f$errorMessage = Field(
    'errorMessage',
    _$errorMessage,
  );
  static DateTime _$timestamp(ChatMessage v) => v.timestamp;
  static const Field<ChatMessage, DateTime> _f$timestamp = Field(
    'timestamp',
    _$timestamp,
  );
  static String? _$senderAlias(ChatMessage v) => v.senderAlias;
  static const Field<ChatMessage, String> _f$senderAlias = Field(
    'senderAlias',
    _$senderAlias,
    opt: true,
  );

  @override
  final MappableFields<ChatMessage> fields = const {
    #id: _f$id,
    #peerKey: _f$peerKey,
    #direction: _f$direction,
    #kind: _f$kind,
    #text: _f$text,
    #attachments: _f$attachments,
    #sessionId: _f$sessionId,
    #state: _f$state,
    #errorMessage: _f$errorMessage,
    #timestamp: _f$timestamp,
    #senderAlias: _f$senderAlias,
  };

  static ChatMessage _instantiate(DecodingData data) {
    return ChatMessage(
      id: data.dec(_f$id),
      peerKey: data.dec(_f$peerKey),
      direction: data.dec(_f$direction),
      kind: data.dec(_f$kind),
      text: data.dec(_f$text),
      attachments: data.dec(_f$attachments),
      sessionId: data.dec(_f$sessionId),
      state: data.dec(_f$state),
      errorMessage: data.dec(_f$errorMessage),
      timestamp: data.dec(_f$timestamp),
      senderAlias: data.dec(_f$senderAlias),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static ChatMessage fromJson(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<ChatMessage>(map);
  }

  static ChatMessage deserialize(String json) {
    return ensureInitialized().decodeJson<ChatMessage>(json);
  }
}

mixin ChatMessageMappable {
  String serialize() {
    return ChatMessageMapper.ensureInitialized().encodeJson<ChatMessage>(
      this as ChatMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return ChatMessageMapper.ensureInitialized().encodeMap<ChatMessage>(
      this as ChatMessage,
    );
  }

  ChatMessageCopyWith<ChatMessage, ChatMessage, ChatMessage> get copyWith =>
      _ChatMessageCopyWithImpl<ChatMessage, ChatMessage>(
        this as ChatMessage,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return ChatMessageMapper.ensureInitialized().stringifyValue(
      this as ChatMessage,
    );
  }

  @override
  bool operator ==(Object other) {
    return ChatMessageMapper.ensureInitialized().equalsValue(
      this as ChatMessage,
      other,
    );
  }

  @override
  int get hashCode {
    return ChatMessageMapper.ensureInitialized().hashValue(this as ChatMessage);
  }
}

extension ChatMessageValueCopy<$R, $Out>
    on ObjectCopyWith<$R, ChatMessage, $Out> {
  ChatMessageCopyWith<$R, ChatMessage, $Out> get $asChatMessage =>
      $base.as((v, t, t2) => _ChatMessageCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class ChatMessageCopyWith<$R, $In extends ChatMessage, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    ChatAttachment,
    ChatAttachmentCopyWith<$R, ChatAttachment, ChatAttachment>
  >
  get attachments;
  $R call({
    String? id,
    String? peerKey,
    MessageDirection? direction,
    MessageKind? kind,
    String? text,
    List<ChatAttachment>? attachments,
    String? sessionId,
    MessageState? state,
    String? errorMessage,
    DateTime? timestamp,
    String? senderAlias,
  });
  ChatMessageCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _ChatMessageCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, ChatMessage, $Out>
    implements ChatMessageCopyWith<$R, ChatMessage, $Out> {
  _ChatMessageCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<ChatMessage> $mapper =
      ChatMessageMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    ChatAttachment,
    ChatAttachmentCopyWith<$R, ChatAttachment, ChatAttachment>
  >
  get attachments => ListCopyWith(
    $value.attachments,
    (v, t) => v.copyWith.$chain(t),
    (v) => call(attachments: v),
  );
  @override
  $R call({
    String? id,
    String? peerKey,
    MessageDirection? direction,
    MessageKind? kind,
    Object? text = $none,
    List<ChatAttachment>? attachments,
    Object? sessionId = $none,
    MessageState? state,
    Object? errorMessage = $none,
    DateTime? timestamp,
    Object? senderAlias = $none,
  }) => $apply(
    FieldCopyWithData({
      if (id != null) #id: id,
      if (peerKey != null) #peerKey: peerKey,
      if (direction != null) #direction: direction,
      if (kind != null) #kind: kind,
      if (text != $none) #text: text,
      if (attachments != null) #attachments: attachments,
      if (sessionId != $none) #sessionId: sessionId,
      if (state != null) #state: state,
      if (errorMessage != $none) #errorMessage: errorMessage,
      if (timestamp != null) #timestamp: timestamp,
      if (senderAlias != $none) #senderAlias: senderAlias,
    }),
  );
  @override
  ChatMessage $make(CopyWithData data) => ChatMessage(
    id: data.get(#id, or: $value.id),
    peerKey: data.get(#peerKey, or: $value.peerKey),
    direction: data.get(#direction, or: $value.direction),
    kind: data.get(#kind, or: $value.kind),
    text: data.get(#text, or: $value.text),
    attachments: data.get(#attachments, or: $value.attachments),
    sessionId: data.get(#sessionId, or: $value.sessionId),
    state: data.get(#state, or: $value.state),
    errorMessage: data.get(#errorMessage, or: $value.errorMessage),
    timestamp: data.get(#timestamp, or: $value.timestamp),
    senderAlias: data.get(#senderAlias, or: $value.senderAlias),
  );

  @override
  ChatMessageCopyWith<$R2, ChatMessage, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _ChatMessageCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

