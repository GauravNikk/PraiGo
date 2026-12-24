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
    bool forceRefresh = false,
  });

  Future<Result<List<Hangout>, HangoutFailure>> fetchEndedHangouts({
    DateTime? now,
    int limit = 60,
  });

  Future<Result<int, HangoutFailure>> fetchActiveCount({DateTime? now});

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

  Future<Result<void, HangoutFailure>> deleteHangout({
    required String hangoutId,
  });

  Future<Result<List<Hangout>, HangoutFailure>> fetchHistoryHangouts({
    required String userId,
    required bool isMainAdmin,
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
