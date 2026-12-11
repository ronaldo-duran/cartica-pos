/// Evento que sale de la caja hacia la nube (contrato en
/// `docs/contracts/api-v1.md`).
class OutgoingEvent {
  const OutgoingEvent({
    required this.id,
    required this.type,
    required this.schemaVersion,
    required this.occurredAt,
    required this.staffId,
    required this.payload,
  });

  final String id;
  final String type;
  final int schemaVersion;
  final DateTime occurredAt;
  final String? staffId;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'schema_version': schemaVersion,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'staff_id': staffId,
    'payload': payload,
  };
}

enum EventStatus { accepted, duplicate, rejected }

class EventResultDto {
  const EventResultDto({required this.id, required this.status, this.error});

  factory EventResultDto.fromJson(Map<String, Object?> json) => EventResultDto(
    id: json['id']! as String,
    status: EventStatus.values.byName(json['status']! as String),
    error: json['error'] as String?,
  );

  final String id;
  final EventStatus status;
  final String? error;
}

class EventUploadDto {
  const EventUploadDto({required this.serverTime, required this.results});

  factory EventUploadDto.fromJson(Map<String, Object?> json) => EventUploadDto(
    serverTime: DateTime.parse(json['server_time']! as String),
    results: [
      for (final item in json['results']! as List<Object?>)
        EventResultDto.fromJson(item! as Map<String, Object?>),
    ],
  );

  final DateTime serverTime;
  final List<EventResultDto> results;
}
