import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../entities/hangout.dart';

class HangoutRules {
  HangoutRules._();

  static bool canJoin(Hangout hangout, String userId) =>
      !hangout.isJoinedBy(userId) && !hangout.isFull;

  static bool canLeave(Hangout hangout, String userId) =>
      hangout.isJoinedBy(userId);

  static Result<Hangout, HangoutFailure> applyJoin(
    Hangout hangout,
    String userId,
  ) {
    if (hangout.isJoinedBy(userId)) {
      return const Failure(AlreadyJoinedFailure());
    }
    if (hangout.isFull) {
      return const Failure(HangoutFullFailure());
    }
    return Success(
      hangout.copyWith(attendeeIds: [...hangout.attendeeIds, userId]),
    );
  }

  static Result<Hangout, HangoutFailure> applyLeave(
    Hangout hangout,
    String userId,
  ) {
    if (!hangout.isJoinedBy(userId)) {
      return const Failure(NotJoinedFailure());
    }
    return Success(
      hangout.copyWith(
        attendeeIds: hangout.attendeeIds.where((id) => id != userId).toList(),
      ),
    );
  }

  static bool isUpcomingWithinWindow(
    Hangout hangout,
    DateTime now, {
    Duration window = AppConstants.upcomingWindow,
    Duration graceBuffer = AppConstants.startedGraceBuffer,
  }) {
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
      ),
    );
  }
}
