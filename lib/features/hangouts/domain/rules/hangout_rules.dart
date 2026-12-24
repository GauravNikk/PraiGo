import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../entities/hangout.dart';

class HangoutRules {
  HangoutRules._();

  static bool canJoin(Hangout hangout, String userId, {DateTime? now}) {
    if (hangout.isJoinedBy(userId) || hangout.isFull) return false;
    if (now != null && !hangout.isJoinLeaveOpenAt(now)) return false;
    return true;
  }

  static bool canLeave(Hangout hangout, String userId, {DateTime? now}) {
    if (!hangout.isJoinedBy(userId)) return false;
    if (now != null && !hangout.isJoinLeaveOpenAt(now)) return false;
    return true;
  }

  static Result<Hangout, HangoutFailure> applyJoin(
    Hangout hangout,
    String userId, {
    DateTime? now,
  }) {
    if (hangout.isJoinedBy(userId)) {
      return const Failure(AlreadyJoinedFailure());
    }
    if (now != null) {
      if (hangout.isEndedAt(now)) return const Failure(HangoutEndedFailure());
      if (hangout.isLateWindowClosedAt(now)) {
        return const Failure(LateWindowClosedFailure());
      }
    } else if (hangout.endedAt != null) {
      return const Failure(HangoutEndedFailure());
    }
    if (hangout.isFull) {
      return const Failure(HangoutFullFailure());
    }
    final remainingPending = hangout.pendingRequestIds
        .where((id) => id != userId)
        .toList(growable: false);
    return Success(
      hangout.copyWith(
        attendeeIds: [...hangout.attendeeIds, userId],
        pendingRequestIds: remainingPending,
      ),
    );
  }

  static Result<Hangout, HangoutFailure> applyLeave(
    Hangout hangout,
    String userId, {
    DateTime? now,
  }) {
    if (!hangout.isJoinedBy(userId)) {
      return const Failure(NotJoinedFailure());
    }
    if (now != null) {
      if (hangout.isEndedAt(now)) return const Failure(HangoutEndedFailure());
      if (hangout.isLateWindowClosedAt(now)) {
        return const Failure(LateWindowClosedFailure());
      }
    } else if (hangout.endedAt != null) {
      return const Failure(HangoutEndedFailure());
    }
    return Success(
      hangout.copyWith(
        attendeeIds: hangout.attendeeIds.where((id) => id != userId).toList(),
      ),
    );
  }

  static Result<Hangout, HangoutFailure> applyEndHangout(
    Hangout hangout,
    DateTime now,
  ) {
    if (hangout.endedAt != null) return Success(hangout);
    return Success(hangout.copyWith(endedAt: now));
  }

  static Result<Hangout, HangoutFailure> applyAcceptRequest(
    Hangout hangout,
    String targetUserId, {
    DateTime? now,
  }) {
    if (now != null && hangout.isEndedAt(now)) {
      return const Failure(HangoutEndedFailure());
    }
    if (hangout.endedAt != null) return const Failure(HangoutEndedFailure());
    if (hangout.isJoinedBy(targetUserId)) {
      return Success(
        hangout.copyWith(
          pendingRequestIds: hangout.pendingRequestIds
              .where((id) => id != targetUserId)
              .toList(growable: false),
        ),
      );
    }
    if (hangout.isFull) return const Failure(HangoutFullFailure());
    return Success(
      hangout.copyWith(
        attendeeIds: [...hangout.attendeeIds, targetUserId],
        pendingRequestIds: hangout.pendingRequestIds
            .where((id) => id != targetUserId)
            .toList(growable: false),
      ),
    );
  }

  static Result<Hangout, HangoutFailure> applyRejectRequest(
    Hangout hangout,
    String targetUserId,
  ) => Success(
    hangout.copyWith(
      pendingRequestIds: hangout.pendingRequestIds
          .where((id) => id != targetUserId)
          .toList(growable: false),
    ),
  );

  static Result<Hangout, HangoutFailure> applyRemoveAttendee(
    Hangout hangout,
    String targetUserId, {
    DateTime? now,
  }) {
    if (now != null && hangout.isEndedAt(now)) {
      return const Failure(HangoutEndedFailure());
    }
    if (hangout.endedAt != null) return const Failure(HangoutEndedFailure());
    if (hangout.isHostedBy(targetUserId)) {
      return const Failure(
        ValidationFailure('The host cannot be removed from their own plan.'),
      );
    }
    if (!hangout.isJoinedBy(targetUserId)) {
      return const Failure(NotJoinedFailure());
    }
    return Success(
      hangout.copyWith(
        attendeeIds: hangout.attendeeIds
            .where((id) => id != targetUserId)
            .toList(growable: false),
        plans: hangout.plans
            .map(
              (p) => p.copyWith(
                participantIds: p.participantIds
                    .where((id) => id != targetUserId)
                    .toList(growable: false),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  static Result<Hangout, HangoutFailure> applyTogglePlanParticipation(
    Hangout hangout,
    String planId,
    String userId, {
    DateTime? now,
  }) {
    if (now != null && hangout.isEndedAt(now)) {
      return const Failure(HangoutEndedFailure());
    }
    if (hangout.endedAt != null) return const Failure(HangoutEndedFailure());
    if (!hangout.isJoinedBy(userId)) {
      return const Failure(
        NotJoinedFailure('Join the hangout first to pick activities.'),
      );
    }
    final nextPlans = hangout.plans
        .map((p) {
          if (p.id != planId) return p;
          final exists = p.isJoinedBy(userId);
          return p.copyWith(
            participantIds: exists
                ? p.participantIds.where((id) => id != userId).toList()
                : [...p.participantIds, userId],
          );
        })
        .toList(growable: false);
    return Success(hangout.copyWith(plans: nextPlans));
  }

  static bool isUpcomingWithinWindow(
    Hangout hangout,
    DateTime now, {
    Duration window = AppConstants.upcomingWindow,
    Duration graceBuffer = AppConstants.startedGraceBuffer,
  }) {
    if (hangout.isEndedAt(now)) return false;
    final earliest = now.subtract(graceBuffer);
    final latest = now.add(window);
    return !hangout.startTime.isBefore(earliest) &&
        !hangout.startTime.isAfter(latest);
  }

  static List<Hangout> sortChronologically(Iterable<Hangout> hangouts) {
    final list = hangouts.toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return List.unmodifiable(list);
  }

  static Result<void, ValidationFailure> validateCreateInput({
    required String title,
    required String place,
    required DateTime startTime,
    required int maxPeople,
    required DateTime now,
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      return const Failure(
        ValidationFailure('Give your hangout a quick title.', field: 'title'),
      );
    }
    if (cleanTitle.length < AppConstants.minTitleLength) {
      return const Failure(
        ValidationFailure(
          'Title must be at least ${AppConstants.minTitleLength} characters.',
          field: 'title',
        ),
      );
    }
    if (cleanTitle.length > AppConstants.maxTitleLength) {
      return const Failure(
        ValidationFailure(
          'Keep title under ${AppConstants.maxTitleLength} characters.',
          field: 'title',
        ),
      );
    }

    final cleanPlace = place.trim();
    if (cleanPlace.isEmpty) {
      return const Failure(
        ValidationFailure('Add a campus spot or landmark.', field: 'place'),
      );
    }
    if (cleanPlace.length < AppConstants.minPlaceLength) {
      return const Failure(
        ValidationFailure(
          'Place must be at least ${AppConstants.minPlaceLength} characters.',
          field: 'place',
        ),
      );
    }
    if (cleanPlace.length > AppConstants.maxPlaceLength) {
      return const Failure(
        ValidationFailure(
          'Keep place under ${AppConstants.maxPlaceLength} characters.',
          field: 'place',
        ),
      );
    }

    if (startTime.isBefore(now.add(AppConstants.minLeadTime))) {
      return const Failure(
        ValidationFailure(
          'Pick a start time at least 5 minutes from now.',
          field: 'startTime',
        ),
      );
    }
    if (startTime.isAfter(now.add(AppConstants.maxLeadTime))) {
      return const Failure(
        ValidationFailure(
          'Keep hangouts within the next 24 hours.',
          field: 'startTime',
        ),
      );
    }

    if (maxPeople < AppConstants.minPeople ||
        maxPeople > AppConstants.maxPeople) {
      return const Failure(
        ValidationFailure(
          'Group size must be between '
          '${AppConstants.minPeople} and ${AppConstants.maxPeople}.',
          field: 'maxPeople',
        ),
      );
    }

    return const Success(null);
  }

  static Result<Hangout, ValidationFailure> buildNewHangout({
    required String id,
    required String title,
    required String place,
    required DateTime startTime,
    required int maxPeople,
    required String hostId,
    required String hostName,
    required String category,
    required DateTime now,
    Duration duration = AppConstants.defaultHangoutDuration,
    List<HangoutPlanItem> plans = const [],
    bool isPaid = false,
    int feeAmount = 0,
  }) {
    final check = validateCreateInput(
      title: title,
      place: place,
      startTime: startTime,
      maxPeople: maxPeople,
      now: now,
    );
    if (check case Failure(:final failure)) {
      return Failure(failure);
    }

    final cleanHost = hostName.trim();
    return Success(
      Hangout(
        id: id,
        title: title.trim(),
        place: place.trim(),
        startTime: startTime,
        maxPeople: maxPeople,
        hostId: hostId,
        hostName: cleanHost.isEmpty ? 'Student' : cleanHost,
        attendeeIds: [hostId],
        category: category,
        duration: duration,
        isPaid: isPaid && feeAmount > 0,
        feeAmount: isPaid && feeAmount > 0 ? feeAmount : 0,
        plans: plans
            .map((p) => p.copyWith(participantIds: [hostId]))
            .toList(growable: false),
      ),
    );
  }
}
