import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/hangout.dart';

class HangoutDto {
  const HangoutDto({
    required this.id,
    required this.title,
    required this.place,
    required this.startTime,
    required this.maxPeople,
    required this.hostId,
    required this.hostName,
    required this.attendeeIds,
    required this.category,
    this.durationMinutes = 60,
    this.endedAt,
    this.pendingRequestIds = const [],
    this.plans = const [],
    this.latitude,
    this.longitude,
    this.isPaid = false,
    this.feeAmount = 0,
  });

  final String id;
  final String title;
  final String place;
  final DateTime startTime;
  final int maxPeople;
  final String hostId;
  final String hostName;
  final List<String> attendeeIds;
  final String category;
  final int durationMinutes;
  final DateTime? endedAt;
  final List<String> pendingRequestIds;
  final List<HangoutPlanItem> plans;
  final double? latitude;
  final double? longitude;
  final bool isPaid;
  final int feeAmount;

  factory HangoutDto.fromEntity(Hangout h) => HangoutDto(
    id: h.id,
    title: h.title,
    place: h.place,
    startTime: h.startTime,
    maxPeople: h.maxPeople,
    hostId: h.hostId,
    hostName: h.hostName,
    attendeeIds: h.attendeeIds,
    category: h.category,
    durationMinutes: h.duration.inMinutes,
    endedAt: h.endedAt,
    pendingRequestIds: h.pendingRequestIds,
    plans: h.plans,
    latitude: h.latitude,
    longitude: h.longitude,
    isPaid: h.isPaid,
    feeAmount: h.feeAmount,
  );

  factory HangoutDto.fromJson(Map<String, dynamic> json) {
    final rawIds = json['attendeeIds'] ?? json['attendee_ids'];
    final maxRaw = json['maxPeople'] ?? json['max_people'];
    final durRaw = json['durationMinutes'] ?? json['duration_minutes'];
    final endedRaw = json['endedAt'] ?? json['ended_at'];
    final pendingRaw = json['pendingRequestIds'] ?? json['pending_request_ids'];
    final feeRaw = json['feeAmount'] ?? json['fee_amount'];
    final isPaidRaw = json['isPaid'] ?? json['is_paid'];

    return HangoutDto(
      id: json['id'].toString(),
      title: json['title'].toString(),
      place: json['place'].toString(),
      startTime: DateTime.parse(
        (json['startTime'] ?? json['start_time']).toString(),
      ).toLocal(),
      maxPeople: maxRaw is int ? maxRaw : int.parse(maxRaw.toString()),
      hostId: (json['hostId'] ?? json['host_id']).toString(),
      hostName: (json['hostName'] ?? json['host_name']).toString(),
      attendeeIds: _stringList(rawIds),
      category: (json['category'] ?? 'chai').toString(),
      durationMinutes: durRaw is int
          ? durRaw
          : int.tryParse(durRaw?.toString() ?? '') ??
                AppConstants.defaultHangoutDuration.inMinutes,
      endedAt: endedRaw != null && endedRaw.toString().isNotEmpty
          ? DateTime.tryParse(endedRaw.toString())?.toLocal()
          : null,
      pendingRequestIds: _stringList(pendingRaw),
      plans: _parsePlans(json['plans']),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      isPaid: isPaidRaw == true,
      feeAmount: feeRaw is int
          ? feeRaw
          : int.tryParse(feeRaw?.toString() ?? '') ?? 0,
    );
  }

  factory HangoutDto.fromSupabaseRow(Map<String, dynamic> row) {
    final rawAttendees = row['hangout_attendees'];
    final maxRaw = row['max_people'];
    final durRaw = row['duration_minutes'];
    final endedRaw = row['ended_at'];
    final feeRaw = row['fee_amount'];

    return HangoutDto(
      id: row['id'].toString(),
      title: row['title'].toString(),
      place: row['place'].toString(),
      startTime: DateTime.parse(row['start_time'].toString()).toLocal(),
      maxPeople: maxRaw is int ? maxRaw : int.parse(maxRaw.toString()),
      hostId: row['host_id'].toString(),
      hostName: row['host_name'].toString(),
      attendeeIds: rawAttendees is List
          ? rawAttendees
                .whereType<Map<String, dynamic>>()
                .where((m) => m['user_id'] != null)
                .map((m) => m['user_id'].toString())
                .toList(growable: false)
          : const [],
      category: (row['category'] ?? 'chai').toString(),
      durationMinutes: durRaw is int
          ? durRaw
          : int.tryParse(durRaw?.toString() ?? '') ??
                AppConstants.defaultHangoutDuration.inMinutes,
      endedAt: endedRaw != null && endedRaw.toString().isNotEmpty
          ? DateTime.tryParse(endedRaw.toString())?.toLocal()
          : null,
      pendingRequestIds: _stringList(row['pending_request_ids']),
      plans: _parsePlans(row['plans']),
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      isPaid: row['is_paid'] == true,
      feeAmount: feeRaw is int
          ? feeRaw
          : int.tryParse(feeRaw?.toString() ?? '') ?? 0,
    );
  }

  static List<String> _stringList(Object? raw) => raw is List
      ? raw.map((e) => e.toString()).toList(growable: false)
      : const [];

  static List<HangoutPlanItem> _parsePlans(Object? raw) {
    if (raw is! List) return const [];
    final out = <HangoutPlanItem>[];
    for (final item in raw) {
      if (item is Map) {
        final map = Map<String, dynamic>.from(item);
        final id = map['id']?.toString() ?? '';
        final title = map['title']?.toString() ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final feeRaw = map['feeAmount'] ?? map['fee_amount'];
        out.add(
          HangoutPlanItem(
            id: id,
            title: title,
            type: (map['type'] ?? 'other').toString(),
            participantIds: _stringList(
              map['participantIds'] ?? map['participant_ids'],
            ),
            isPaid: (map['isPaid'] ?? map['is_paid']) == true,
            feeAmount: feeRaw is int
                ? feeRaw
                : int.tryParse(feeRaw?.toString() ?? '') ?? 0,
          ),
        );
      }
    }
    return List.unmodifiable(out);
  }

  static List<Map<String, dynamic>> serializePlans(List<HangoutPlanItem> plans) =>
      plans
          .map(
            (p) => {
              'id': p.id,
              'title': p.title,
              'type': p.type,
              'participantIds': p.participantIds,
              'isPaid': p.isPaid,
              'feeAmount': p.feeAmount,
            },
          )
          .toList(growable: false);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'place': place,
    'startTime': startTime.toUtc().toIso8601String(),
    'maxPeople': maxPeople,
    'hostId': hostId,
    'hostName': hostName,
    'attendeeIds': attendeeIds,
    'category': category,
    'durationMinutes': durationMinutes,
    'endedAt': endedAt?.toUtc().toIso8601String(),
    'pendingRequestIds': pendingRequestIds,
    'plans': serializePlans(plans),
    'latitude': latitude,
    'longitude': longitude,
    'isPaid': isPaid,
    'feeAmount': feeAmount,
  };

  Hangout toEntity() => Hangout(
    id: id,
    title: title,
    place: place,
    startTime: startTime,
    maxPeople: maxPeople,
    hostId: hostId,
    hostName: hostName,
    attendeeIds: attendeeIds,
    category: category,
    duration: Duration(minutes: durationMinutes),
    endedAt: endedAt,
    pendingRequestIds: pendingRequestIds,
    plans: plans,
    latitude: latitude,
    longitude: longitude,
    isPaid: isPaid,
    feeAmount: feeAmount,
  );
}
