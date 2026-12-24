import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../entities/hangout.dart';

abstract interface class HangoutRepository {
  Future<Result<List<Hangout>, HangoutFailure>> fetchUpcomingHangouts({
    DateTime? now,
    int offset = 0,
    int limit = AppConstants.feedPageSize,
    bool includeEnded = false,
  });

  Future<Result<Hangout, HangoutFailure>> createHangout(Hangout hangout);

  Future<Result<Hangout, HangoutFailure>> joinHangout({
    required String hangoutId,
    required String userId,
  });

  Future<Result<Hangout, HangoutFailure>> leaveHangout({
    required String hangoutId,
    required String userId,
  });

  Future<Result<Hangout, HangoutFailure>> endHangout({
    required String hangoutId,
    required DateTime endedAt,
  });

  Future<Result<Hangout, HangoutFailure>> acceptRequest({
    required String hangoutId,
    required String userId,
  });

  Future<Result<Hangout, HangoutFailure>> rejectRequest({
    required String hangoutId,
    required String userId,
  });

  Future<Result<Hangout, HangoutFailure>> removeAttendee({
    required String hangoutId,
    required String userId,
  });

  Future<Result<Hangout, HangoutFailure>> togglePlanItem({
    required String hangoutId,
    required String planId,
    required String userId,
  });
}
