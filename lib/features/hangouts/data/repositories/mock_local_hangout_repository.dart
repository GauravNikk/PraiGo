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
  });

  final LocalStorageSource _storage;
  final Duration latency;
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
  }) async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
    try {
      final refTime = now ?? DateTime.now();
      final all = await _load(refTime);
      final sorted = HangoutRules.sortChronologically(
        all.where((h) => HangoutRules.isUpcomingWithinWindow(h, refTime)),
      );
      final page = sorted.skip(offset).take(limit).toList(growable: false);
      return Success(page);
    } catch (_) {
      return const Failure(NetworkFailure('Failed to load local hangouts.'));
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> createHangout(Hangout hangout) async {
    try {
      final next = HangoutRules.sortChronologically([
        ...await _load(DateTime.now()),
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
  }) => _mutate(hangoutId, (h) => HangoutRules.applyJoin(h, userId), 'Could not join right now.');

  @override
  Future<Result<Hangout, HangoutFailure>> leaveHangout({
    required String hangoutId,
    required String userId,
  }) => _mutate(hangoutId, (h) => HangoutRules.applyLeave(h, userId), 'Could not leave right now.');

  Future<Result<Hangout, HangoutFailure>> _mutate(
    String hangoutId,
    Result<Hangout, HangoutFailure> Function(Hangout) transform,
    String fallbackError,
  ) async {
    try {
      final all = await _load(DateTime.now());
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
