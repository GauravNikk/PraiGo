import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../entities/hangout.dart';

abstract interface class HangoutRepository {
  Future<Result<List<Hangout>, HangoutFailure>> fetchUpcomingHangouts({
    DateTime? now,
    int offset = 0,
    int limit = AppConstants.feedPageSize,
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
}
