import 'package:dart_mappable/dart_mappable.dart';
import 'package:localsend_isolates/model/device.dart';

part 'conversation.mapper.dart';

/// A chat thread with one peer device.
@MappableClass()
class Conversation with ConversationMappable {
  /// See [peerKeyOf].
  final String peerKey;

  /// The last known fingerprint of the peer (empty for anonymous peers).
  final String fingerprint;

  /// The last known alias (the favorite alias if available).
  final String alias;
  final DeviceType deviceType;
  final String? deviceModel;

  /// The last known address, used to show the peer while it is not discovered.
  final String? ip;
  final int? port;
  final bool https;

  /// Time of the last message in UTC.
  final DateTime lastActivity;

  /// Number of incoming messages since the conversation has been opened the last time.
  final int unreadCount;

  const Conversation({
    required this.peerKey,
    required this.fingerprint,
    required this.alias,
    required this.deviceType,
    required this.deviceModel,
    required this.ip,
    required this.port,
    required this.https,
    required this.lastActivity,
    required this.unreadCount,
  });

  static const fromJson = ConversationMapper.fromJson;
}
