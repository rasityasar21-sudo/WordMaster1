import 'dart:convert';

/// Immutable, uniquely identified activity emitted by one installation.
/// IDs should be globally unique (UUID recommended). Never include credentials
/// or unnecessary personal data in an event payload.
class ProgressSyncEvent {
  const ProgressSyncEvent({
    required this.id,
    required this.deviceId,
    required this.type,
    required this.occurredAt,
    required this.payload,
  });

  final String id;
  final String deviceId;
  final String type;
  final DateTime occurredAt;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => {
        'id': id,
        'deviceId': deviceId,
        'type': type,
        'occurredAt': occurredAt.toUtc().toIso8601String(),
        'payload': payload,
      };

  factory ProgressSyncEvent.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    if (rawPayload is! Map) {
      throw const FormatException('Sync event payload must be an object.');
    }
    final id = json['id'];
    final deviceId = json['deviceId'];
    final type = json['type'];
    final occurredAt = json['occurredAt'];
    if (id is! String || id.isEmpty || deviceId is! String ||
        deviceId.isEmpty || type is! String || type.isEmpty ||
        occurredAt is! String) {
      throw const FormatException('Sync event metadata is invalid.');
    }
    return ProgressSyncEvent(
      id: id,
      deviceId: deviceId,
      type: type,
      occurredAt: DateTime.parse(occurredAt).toUtc(),
      payload: Map<String, Object?>.from(rawPayload),
    );
  }

  String get canonicalJson => jsonEncode(_normalize(toJson()));

  static Object? _normalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _normalize(value[key])};
    }
    if (value is List) return value.map(_normalize).toList();
    return value;
  }
}