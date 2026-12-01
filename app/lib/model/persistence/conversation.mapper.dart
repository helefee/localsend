// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'conversation.dart';

class ConversationMapper extends ClassMapperBase<Conversation> {
  ConversationMapper._();

  static ConversationMapper? _instance;
  static ConversationMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = ConversationMapper._());
      DeviceTypeMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'Conversation';

  static String _$peerKey(Conversation v) => v.peerKey;
  static const Field<Conversation, String> _f$peerKey = Field(
    'peerKey',
    _$peerKey,
  );
  static String _$fingerprint(Conversation v) => v.fingerprint;
  static const Field<Conversation, String> _f$fingerprint = Field(
    'fingerprint',
    _$fingerprint,
  );
  static String _$alias(Conversation v) => v.alias;
  static const Field<Conversation, String> _f$alias = Field('alias', _$alias);
  static DeviceType _$deviceType(Conversation v) => v.deviceType;
  static const Field<Conversation, DeviceType> _f$deviceType = Field(
    'deviceType',
    _$deviceType,
  );
  static String? _$deviceModel(Conversation v) => v.deviceModel;
  static const Field<Conversation, String> _f$deviceModel = Field(
    'deviceModel',
    _$deviceModel,
  );
  static String? _$ip(Conversation v) => v.ip;
  static const Field<Conversation, String> _f$ip = Field('ip', _$ip);
  static int? _$port(Conversation v) => v.port;
  static const Field<Conversation, int> _f$port = Field('port', _$port);
  static bool _$https(Conversation v) => v.https;
  static const Field<Conversation, bool> _f$https = Field('https', _$https);
  static DateTime _$lastActivity(Conversation v) => v.lastActivity;
  static const Field<Conversation, DateTime> _f$lastActivity = Field(
    'lastActivity',
    _$lastActivity,
  );
  static int _$unreadCount(Conversation v) => v.unreadCount;
  static const Field<Conversation, int> _f$unreadCount = Field(
    'unreadCount',
    _$unreadCount,
  );

  @override
  final MappableFields<Conversation> fields = const {
    #peerKey: _f$peerKey,
    #fingerprint: _f$fingerprint,
    #alias: _f$alias,
    #deviceType: _f$deviceType,
    #deviceModel: _f$deviceModel,
    #ip: _f$ip,
    #port: _f$port,
    #https: _f$https,
    #lastActivity: _f$lastActivity,
    #unreadCount: _f$unreadCount,
  };

  static Conversation _instantiate(DecodingData data) {
    return Conversation(
      peerKey: data.dec(_f$peerKey),
      fingerprint: data.dec(_f$fingerprint),
      alias: data.dec(_f$alias),
      deviceType: data.dec(_f$deviceType),
      deviceModel: data.dec(_f$deviceModel),
      ip: data.dec(_f$ip),
      port: data.dec(_f$port),
      https: data.dec(_f$https),
      lastActivity: data.dec(_f$lastActivity),
      unreadCount: data.dec(_f$unreadCount),
    );
  }

  @override
  final Function instantiate = _instantiate;

  static Conversation fromJson(Map<String, dynamic> map) {
    return ensureInitialized().decodeMap<Conversation>(map);
  }

  static Conversation deserialize(String json) {
    return ensureInitialized().decodeJson<Conversation>(json);
  }
}

mixin ConversationMappable {
  String serialize() {
    return ConversationMapper.ensureInitialized().encodeJson<Conversation>(
      this as Conversation,
    );
  }

  Map<String, dynamic> toJson() {
    return ConversationMapper.ensureInitialized().encodeMap<Conversation>(
      this as Conversation,
    );
  }

  ConversationCopyWith<Conversation, Conversation, Conversation> get copyWith =>
      _ConversationCopyWithImpl<Conversation, Conversation>(
        this as Conversation,
        $identity,
        $identity,
      );
  @override
  String toString() {
    return ConversationMapper.ensureInitialized().stringifyValue(
      this as Conversation,
    );
  }

  @override
  bool operator ==(Object other) {
    return ConversationMapper.ensureInitialized().equalsValue(
      this as Conversation,
      other,
    );
  }

  @override
  int get hashCode {
    return ConversationMapper.ensureInitialized().hashValue(
      this as Conversation,
    );
  }
}

extension ConversationValueCopy<$R, $Out>
    on ObjectCopyWith<$R, Conversation, $Out> {
  ConversationCopyWith<$R, Conversation, $Out> get $asConversation =>
      $base.as((v, t, t2) => _ConversationCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class ConversationCopyWith<$R, $In extends Conversation, $Out>
    implements ClassCopyWith<$R, $In, $Out> {
  $R call({
    String? peerKey,
    String? fingerprint,
    String? alias,
    DeviceType? deviceType,
    String? deviceModel,
    String? ip,
    int? port,
    bool? https,
    DateTime? lastActivity,
    int? unreadCount,
  });
  ConversationCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _ConversationCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, Conversation, $Out>
    implements ConversationCopyWith<$R, Conversation, $Out> {
  _ConversationCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<Conversation> $mapper =
      ConversationMapper.ensureInitialized();
  @override
  $R call({
    String? peerKey,
    String? fingerprint,
    String? alias,
    DeviceType? deviceType,
    Object? deviceModel = $none,
    Object? ip = $none,
    Object? port = $none,
    bool? https,
    DateTime? lastActivity,
    int? unreadCount,
  }) => $apply(
    FieldCopyWithData({
      if (peerKey != null) #peerKey: peerKey,
      if (fingerprint != null) #fingerprint: fingerprint,
      if (alias != null) #alias: alias,
      if (deviceType != null) #deviceType: deviceType,
      if (deviceModel != $none) #deviceModel: deviceModel,
      if (ip != $none) #ip: ip,
      if (port != $none) #port: port,
      if (https != null) #https: https,
      if (lastActivity != null) #lastActivity: lastActivity,
      if (unreadCount != null) #unreadCount: unreadCount,
    }),
  );
  @override
  Conversation $make(CopyWithData data) => Conversation(
    peerKey: data.get(#peerKey, or: $value.peerKey),
    fingerprint: data.get(#fingerprint, or: $value.fingerprint),
    alias: data.get(#alias, or: $value.alias),
    deviceType: data.get(#deviceType, or: $value.deviceType),
    deviceModel: data.get(#deviceModel, or: $value.deviceModel),
    ip: data.get(#ip, or: $value.ip),
    port: data.get(#port, or: $value.port),
    https: data.get(#https, or: $value.https),
    lastActivity: data.get(#lastActivity, or: $value.lastActivity),
    unreadCount: data.get(#unreadCount, or: $value.unreadCount),
  );

  @override
  ConversationCopyWith<$R2, Conversation, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _ConversationCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

