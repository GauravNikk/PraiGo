class Hangout {
  Hangout({
    required this.id,
    required this.title,
    required this.place,
    required this.startTime,
    required this.maxPeople,
    required this.hostId,
    required this.hostName,
    required List<String> attendeeIds,
    this.category = 'chai',
  }) : attendeeIds = List.unmodifiable(attendeeIds);

  final String id;
  final String title;
  final String place;
  final DateTime startTime;
  final int maxPeople;
  final String hostId;
  final String hostName;
  final List<String> attendeeIds;
  final String category;

  int get joinedCount => attendeeIds.length;
  int get spotsLeft => (maxPeople - attendeeIds.length).clamp(0, maxPeople);
  bool get isFull => spotsLeft == 0;
  bool isJoinedBy(String userId) => attendeeIds.contains(userId);
  bool isHostedBy(String userId) => hostId == userId;

  Hangout copyWith({
    String? id,
    String? title,
    String? place,
    DateTime? startTime,
    int? maxPeople,
    String? hostId,
    String? hostName,
    List<String>? attendeeIds,
    String? category,
  }) => Hangout(
    id: id ?? this.id,
    title: title ?? this.title,
    place: place ?? this.place,
    startTime: startTime ?? this.startTime,
    maxPeople: maxPeople ?? this.maxPeople,
    hostId: hostId ?? this.hostId,
    hostName: hostName ?? this.hostName,
    attendeeIds: attendeeIds ?? this.attendeeIds,
    category: category ?? this.category,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Hangout) return false;
    if (id != other.id ||
        title != other.title ||
        place != other.place ||
        !startTime.isAtSameMomentAs(other.startTime) ||
        maxPeople != other.maxPeople ||
        hostId != other.hostId ||
        hostName != other.hostName ||
        category != other.category ||
        attendeeIds.length != other.attendeeIds.length) {
      return false;
    }
    for (var i = 0; i < attendeeIds.length; i++) {
      if (attendeeIds[i] != other.attendeeIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    place,
    startTime.toUtc(),
    maxPeople,
    hostId,
    hostName,
    category,
    Object.hashAll(attendeeIds),
  );
}
