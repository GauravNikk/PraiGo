import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/hangout.dart';
import '../../domain/repositories/hangout_repository.dart';
import '../../domain/rules/hangout_rules.dart';
import '../datasources/local_storage_source.dart';
import '../datasources/mock_seed_data.dart';
import '../models/hangout_dto.dart';

class MockLocalHangoutRepository implements HangoutRepository {
  MockLocalHangoutRepository(
    this._storage, {
    this.latency = AppConstants.mockFetchDelay,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LocalStorageSource _storage;
  final Duration latency;
  final DateTime Function() _clock;
  List<Hangout>? _cache;

  Future<List<Hangout>> _load(DateTime now) async {
    if (_cache case final cached?) return cached;

    final stored = _storage.readHangouts();
    if (stored != null && stored.isNotEmpty) {
      final entities = stored.map((d) => d.toEntity()).toList();
      if (entities.any((h) => HangoutRules.isUpcomingWithinWindow(h, now))) {
        return _cache = HangoutRules.sortChronologically(entities);
      }
    }

    final seeded = HangoutRules.sortChronologically(
      MockSeedData.generate(now: now),
    );
    _cache = seeded;
    await _save(seeded);
    return seeded;
  }

  Future<void> _save(List<Hangout> items) =>
      _storage.writeHangouts(items.map(HangoutDto.fromEntity).toList());

  @override
  Future<Result<List<Hangout>, HangoutFailure>> fetchUpcomingHangouts({
    DateTime? now,
    int offset = 0,
    int limit = AppConstants.feedPageSize,
    bool includeEnded = false,
    bool forceRefresh = false,
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    try {
      if (forceRefresh) _cache = null;
      final refTime = now ?? _clock();
      final all = await _load(refTime);
      final filtered = includeEnded
          ? all.where(
              (h) =>
                  !h.startTime.isBefore(
                    refTime.subtract(AppConstants.endedLookbackWindow),
                  ) &&
                  !h.startTime.isAfter(
                    refTime.add(AppConstants.upcomingWindow),
                  ),
            )
          : all.where((h) => HangoutRules.isUpcomingWithinWindow(h, refTime));
      final sorted = HangoutRules.sortChronologically(filtered);
      return Success(sorted.skip(offset).take(limit).toList(growable: false));
    } catch (_) {
      return const Failure(NetworkFailure('Failed to load local hangouts.'));
    }
  }

  @override
  Future<Result<List<Hangout>, HangoutFailure>> fetchEndedHangouts({
    DateTime? now,
    int limit = 60,
  }) async {
    try {
      final refTime = now ?? _clock();
      final all = await _load(refTime);
      final ended = all
          .where(
            (h) =>
                h.isEndedAt(refTime) &&
                !h.startTime.isBefore(
                  refTime.subtract(AppConstants.endedLookbackWindow),
                ),
          )
          .toList()
        ..sort(
          (a, b) => (b.endedAt ?? b.endTime).compareTo(a.endedAt ?? a.endTime),
        );
      return Success(ended.take(limit).toList(growable: false));
    } catch (_) {
      return const Failure(NetworkFailure('Failed to load ended hangouts.'));
    }
  }

  @override
  Future<Result<int, HangoutFailure>> fetchActiveCount({DateTime? now}) async {
    try {
      final refTime = now ?? _clock();
      final all = await _load(refTime);
      final count = all
          .where(
            (h) =>
                !h.isEndedAt(refTime) &&
                HangoutRules.isUpcomingWithinWindow(h, refTime),
          )
          .length;
      return Success(count);
    } catch (_) {
      return const Failure(NetworkFailure('Failed to count active hangouts.'));
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> createHangout(Hangout hangout) async {
    try {
      final next = HangoutRules.sortChronologically([
        ...await _load(_clock()),
        hangout,
      ]);
      _cache = next;
      await _save(next);
      return Success(hangout);
    } catch (_) {
      return const Failure(NetworkFailure('Could not save your hangout.'));
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> joinHangout({
    required String hangoutId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyJoin(h, userId, now: _clock()),
    'Could not join right now.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> leaveHangout({
    required String hangoutId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyLeave(h, userId, now: _clock()),
    'Could not leave right now.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> endHangout({
    required String hangoutId,
    required DateTime endedAt,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyEndHangout(h, endedAt),
    'Could not end hangout.',
  );

  @override
  Future<Result<void, HangoutFailure>> deleteHangout({
    required String hangoutId,
  }) async {
    try {
      final all = await _load(_clock());
      final exists = all.any((h) => h.id == hangoutId);
      if (!exists) return const Failure(HangoutNotFoundFailure());
      final next = all.where((h) => h.id != hangoutId).toList(growable: false);
      _cache = HangoutRules.sortChronologically(next);
      await _save(_cache!);
      return const Success(null);
    } catch (_) {
      return const Failure(NetworkFailure('Could not delete hangout.'));
    }
  }

  @override
  Future<Result<List<Hangout>, HangoutFailure>> fetchHistoryHangouts({
    required String userId,
    required bool isMainAdmin,
  }) async {
    try {
      final all = await _load(_clock());
      final filtered = isMainAdmin
          ? all
          : all.where((h) => h.isHostedBy(userId) || h.isJoinedBy(userId));
      final sorted = filtered.toList()
        ..sort(
          (a, b) => (b.endedAt ?? b.startTime).compareTo(
            a.endedAt ?? a.startTime,
          ),
        );
      return Success(List.unmodifiable(sorted));
    } catch (_) {
      return const Failure(NetworkFailure('Could not load history.'));
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> acceptRequest({
    required String hangoutId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyAcceptRequest(h, userId, now: _clock()),
    'Could not accept request.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> rejectRequest({
    required String hangoutId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyRejectRequest(h, userId),
    'Could not decline request.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> removeAttendee({
    required String hangoutId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyRemoveAttendee(h, userId, now: _clock()),
    'Could not remove member.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> togglePlanItem({
    required String hangoutId,
    required String planId,
    required String userId,
  }) => _mutate(
    hangoutId,
    (h) => HangoutRules.applyTogglePlanParticipation(
      h,
      planId,
      userId,
      now: _clock(),
    ),
    'Could not update activity.',
  );

  Future<Result<Hangout, HangoutFailure>> _mutate(
    String hangoutId,
    Result<Hangout, HangoutFailure> Function(Hangout) transform,
    String fallbackError,
  ) async {
    try {
      final all = await _load(_clock());
      final idx = all.indexWhere((h) => h.id == hangoutId);
      if (idx == -1) return const Failure(HangoutNotFoundFailure());

      final updated = transform(all[idx]);
      if (updated case Failure(:final failure)) return Failure(failure);

      final item = (updated as Success<Hangout, HangoutFailure>).value;
      final next = [...all]..[idx] = item;
      _cache = HangoutRules.sortChronologically(next);
      await _save(_cache!);
      return Success(item);
    } catch (_) {
      return Failure(NetworkFailure(fallbackError));
    }
  }
}
