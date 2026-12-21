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
  );

  factory HangoutDto.fromJson(Map<String, dynamic> json) {
    final rawIds = json['attendeeIds'] ?? json['attendee_ids'];
    final maxRaw = json['maxPeople'] ?? json['max_people'];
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
      attendeeIds: rawIds is List
          ? rawIds.map((e) => e.toString()).toList(growable: false)
          : const [],
      category: (json['category'] ?? 'chai').toString(),
    );
  }

  factory HangoutDto.fromSupabaseRow(Map<String, dynamic> row) {
    final rawAttendees = row['hangout_attendees'];
    final maxRaw = row['max_people'];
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
    );
  }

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
  );
}
