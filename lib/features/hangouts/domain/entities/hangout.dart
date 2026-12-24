import '../../../../core/constants/app_constants.dart';

class HangoutPlanItem {
  HangoutPlanItem({
    required this.id,
    required this.title,
    this.type = 'other',
    List<String> participantIds = const [],
    this.isPaid = false,
    this.feeAmount = 0,
  }) : participantIds = List.unmodifiable(participantIds);

  final String id;
  final String title;
  final String type; // chai | food | game | discussion | other
  final List<String> participantIds;
  final bool isPaid;
  final int feeAmount;

  bool isJoinedBy(String userId) => participantIds.contains(userId);

  String get feeLabel => isPaid && feeAmount > 0 ? '₹$feeAmount' : 'Free';

  HangoutPlanItem copyWith({
    String? id,
    String? title,
    String? type,
    List<String>? participantIds,
    bool? isPaid,
    int? feeAmount,
  }) => HangoutPlanItem(
    id: id ?? this.id,
    title: title ?? this.title,
    type: type ?? this.type,
    participantIds: participantIds ?? this.participantIds,
    isPaid: isPaid ?? this.isPaid,
    feeAmount: feeAmount ?? this.feeAmount,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HangoutPlanItem) return false;
    if (id != other.id ||
        title != other.title ||
        type != other.type ||
        isPaid != other.isPaid ||
        feeAmount != other.feeAmount ||
        participantIds.length != other.participantIds.length) {
      return false;
    }
    for (var i = 0; i < participantIds.length; i++) {
      if (participantIds[i] != other.participantIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    type,
    isPaid,
    feeAmount,
    Object.hashAll(participantIds),
  );
}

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
    this.duration = AppConstants.defaultHangoutDuration,
    this.endedAt,
    List<String> pendingRequestIds = const [],
    List<HangoutPlanItem> plans = const [],
    this.latitude,
    this.longitude,
    this.isPaid = false,
    this.feeAmount = 0,
  }) : attendeeIds = List.unmodifiable(attendeeIds),
       pendingRequestIds = List.unmodifiable(pendingRequestIds),
       plans = List.unmodifiable(plans);

  final String id;
  final String title;
  final String place;
  final DateTime startTime;
  final int maxPeople;
  final String hostId;
  final String hostName;
  final List<String> attendeeIds;
  final String category;
  final Duration duration;
  final DateTime? endedAt;
  final List<String> pendingRequestIds;
  final List<HangoutPlanItem> plans;
  final double? latitude;
  final double? longitude;
  final bool isPaid;
  final int feeAmount;

  int get joinedCount => attendeeIds.length;
  int get spotsLeft => (maxPeople - attendeeIds.length).clamp(0, maxPeople);
  bool get isFull => spotsLeft == 0;
  DateTime get endTime => startTime.add(duration);
  DateTime get joinLeaveCutoff =>
      startTime.add(AppConstants.startedGraceBuffer);

  String get feeLabel => isPaid && feeAmount > 0 ? '₹$feeAmount' : 'Free';

  bool isEndedAt(DateTime now) => endedAt != null || !now.isBefore(endTime);

  bool isLateWindowClosedAt(DateTime now) =>
      !isEndedAt(now) && !now.isBefore(joinLeaveCutoff);

  bool isJoinLeaveOpenAt(DateTime now) =>
      !isEndedAt(now) && now.isBefore(joinLeaveCutoff);

  bool isJoinedBy(String userId) => attendeeIds.contains(userId);
  bool isRequestedBy(String userId) => pendingRequestIds.contains(userId);
  bool isHostedBy(String userId) => hostId == userId;

  bool canManage(String userId, {required bool isMainAdmin}) =>
      isMainAdmin || isHostedBy(userId);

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
    Duration? duration,
    DateTime? endedAt,
    bool clearEndedAt = false,
    List<String>? pendingRequestIds,
    List<HangoutPlanItem>? plans,
    double? latitude,
    double? longitude,
    bool? isPaid,
    int? feeAmount,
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
    duration: duration ?? this.duration,
    endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
    pendingRequestIds: pendingRequestIds ?? this.pendingRequestIds,
    plans: plans ?? this.plans,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    isPaid: isPaid ?? this.isPaid,
    feeAmount: feeAmount ?? this.feeAmount,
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
        duration != other.duration ||
        isPaid != other.isPaid ||
        feeAmount != other.feeAmount ||
        (endedAt == null) != (other.endedAt == null) ||
        (endedAt != null && !endedAt!.isAtSameMomentAs(other.endedAt!)) ||
        latitude != other.latitude ||
        longitude != other.longitude ||
        attendeeIds.length != other.attendeeIds.length ||
        pendingRequestIds.length != other.pendingRequestIds.length ||
        plans.length != other.plans.length) {
      return false;
    }
    for (var i = 0; i < attendeeIds.length; i++) {
      if (attendeeIds[i] != other.attendeeIds[i]) return false;
    }
    for (var i = 0; i < pendingRequestIds.length; i++) {
      if (pendingRequestIds[i] != other.pendingRequestIds[i]) return false;
    }
    for (var i = 0; i < plans.length; i++) {
      if (plans[i] != other.plans[i]) return false;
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
    duration,
    isPaid,
    feeAmount,
    endedAt?.toUtc(),
    Object.hashAll(attendeeIds),
    Object.hashAll(pendingRequestIds),
    Object.hashAll(plans),
  );
}
