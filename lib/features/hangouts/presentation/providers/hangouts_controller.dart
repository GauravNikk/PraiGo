import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/hangout.dart';
import '../../domain/rules/hangout_rules.dart';
import 'hangout_providers.dart';

class HangoutsController extends AsyncNotifier<List<Hangout>> {
  static const _uuid = Uuid();

  static String planPendingKey(String hangoutId, String planId) =>
      'plan:$hangoutId:$planId';

  @override
  Future<List<Hangout>> build() async =>
      HangoutRules.sortChronologically(await _fetchPage(offset: 0));

  Future<List<Hangout>> _fetchPage({
    required int offset,
    bool forceRefresh = false,
  }) async {
    final result = await ref
        .read(hangoutRepositoryProvider)
        .fetchUpcomingHangouts(
          now: ref.read(clockProvider)(),
          offset: offset,
          limit: AppConstants.feedPageSize,
          includeEnded: false,
          forceRefresh: forceRefresh,
        );

    return switch (result) {
      Success(:final value) => () {
        ref.read(hasMoreHangoutsProvider.notifier).state =
            value.length >= AppConstants.feedPageSize;
        return value;
      }(),
      Failure(:final failure) => throw failure,
    };
  }

  /// Clears all cached feed/profile/history state and reloads fresh from server.
  Future<void> refresh() async {
    ref.read(hasMoreHangoutsProvider.notifier).state = false;
    ref.read(isLoadingMoreHangoutsProvider.notifier).state = false;
    ref.invalidate(attendeeProfilesProvider);
    ref.invalidate(activeHangoutCountProvider);
    ref.invalidate(endedHangoutsProvider);
    state = const AsyncLoading();

    try {
      final firstPage = await _fetchPage(offset: 0, forceRefresh: true);
      state = AsyncData(HangoutRules.sortChronologically(firstPage));
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<Result<void, HangoutFailure>?> loadMore() async {
    if (!ref.read(hasMoreHangoutsProvider) ||
        ref.read(isLoadingMoreHangoutsProvider)) {
      return null;
    }
    final current = state.valueOrNull;
    if (current == null) return null;

    ref.read(isLoadingMoreHangoutsProvider.notifier).state = true;
    try {
      final nextPage = await _fetchPage(offset: current.length);
      final existingIds = current.map((h) => h.id).toSet();
      final merged = [
        ...current,
        ...nextPage.where((h) => existingIds.add(h.id)),
      ];
      state = AsyncData(HangoutRules.sortChronologically(merged));
      return const Success(null);
    } on HangoutFailure catch (failure) {
      return Failure(failure);
    } catch (_) {
      return const Failure(NetworkFailure('Could not load more hangouts.'));
    } finally {
      ref.read(isLoadingMoreHangoutsProvider.notifier).state = false;
    }
  }

  Future<Result<Hangout, HangoutFailure>> createHangout({
    required String title,
    required String place,
    required DateTime startTime,
    required int maxPeople,
    required String category,
    Duration duration = AppConstants.defaultHangoutDuration,
    List<HangoutPlanItem> plans = const [],
    bool isPaid = false,
    int feeAmount = 0,
  }) async {
    final built = HangoutRules.buildNewHangout(
      id: _uuid.v4(),
      title: title,
      place: place,
      startTime: startTime,
      maxPeople: maxPeople,
      hostId: ref.read(currentUserIdProvider),
      hostName: ref.read(currentUserNameProvider),
      category: category,
      now: ref.read(clockProvider)(),
      duration: duration,
      plans: plans,
      isPaid: isPaid,
      feeAmount: feeAmount,
    );
    if (built case Failure(:final failure)) return Failure(failure);

    final draft = (built as Success<Hangout, ValidationFailure>).value;
    final res = await ref.read(hangoutRepositoryProvider).createHangout(draft);
    if (res case Success(:final value)) {
      final current = state.valueOrNull ?? const [];
      state = AsyncData(HangoutRules.sortChronologically([...current, value]));
      ref.invalidate(activeHangoutCountProvider);
    }
    return res;
  }

  Future<Result<void, HangoutFailure>?> join(String hangoutId) {
    final now = ref.read(clockProvider)();
    return _updateMember(
      hangoutId,
      (h, uid) => HangoutRules.applyJoin(h, uid, now: now),
      (uid) => ref
          .read(hangoutRepositoryProvider)
          .joinHangout(hangoutId: hangoutId, userId: uid),
    );
  }

  Future<Result<void, HangoutFailure>?> leave(String hangoutId) {
    final now = ref.read(clockProvider)();
    return _updateMember(
      hangoutId,
      (h, uid) => HangoutRules.applyLeave(h, uid, now: now),
      (uid) => ref
          .read(hangoutRepositoryProvider)
          .leaveHangout(hangoutId: hangoutId, userId: uid),
    );
  }

  Future<Result<void, HangoutFailure>?> endHangout(String hangoutId) async {
    final now = ref.read(clockProvider)();
    final isMainAdmin = ref.read(isMainAdminProvider);
    final res = await _updateMember(
      hangoutId,
      (h, uid) => h.canManage(uid, isMainAdmin: isMainAdmin)
          ? HangoutRules.applyEndHangout(h, now)
          : const Failure(NotAuthorizedFailure()),
      (_) => ref
          .read(hangoutRepositoryProvider)
          .endHangout(hangoutId: hangoutId, endedAt: now),
    );
    if (res?.isSuccess == true) {
      ref.invalidate(activeHangoutCountProvider);
      ref.invalidate(endedHangoutsProvider);
    }
    return res;
  }

  Future<Result<void, HangoutFailure>?> deleteHangout(String hangoutId) async {
    final pending = ref.read(pendingActionIdsProvider.notifier);
    if (ref.read(pendingActionIdsProvider).contains(hangoutId)) return null;

    final snapshot = state.valueOrNull;
    if (snapshot == null) return const Failure(HangoutNotFoundFailure());

    final idx = snapshot.indexWhere((h) => h.id == hangoutId);
    if (idx == -1) return const Failure(HangoutNotFoundFailure());

    final uid = ref.read(currentUserIdProvider);
    final isMainAdmin = ref.read(isMainAdminProvider);
    if (!snapshot[idx].canManage(uid, isMainAdmin: isMainAdmin)) {
      return const Failure(NotAuthorizedFailure());
    }

    pending.add(hangoutId);
    state = AsyncData(
      List.unmodifiable(snapshot.where((h) => h.id != hangoutId)),
    );

    try {
      final res = await ref
          .read(hangoutRepositoryProvider)
          .deleteHangout(hangoutId: hangoutId);
      if (res case Failure(:final failure)) {
        state = AsyncData(snapshot);
        return Failure(failure);
      }
      ref.invalidate(activeHangoutCountProvider);
      ref.invalidate(endedHangoutsProvider);
      return const Success(null);
    } catch (_) {
      state = AsyncData(snapshot);
      return const Failure(NetworkFailure('Could not delete hangout.'));
    } finally {
      pending.remove(hangoutId);
    }
  }

  Future<Result<void, HangoutFailure>?> acceptRequest(
    String hangoutId,
    String targetUserId,
  ) {
    final now = ref.read(clockProvider)();
    final isMainAdmin = ref.read(isMainAdminProvider);
    return _updateMember(
      hangoutId,
      (h, uid) => h.canManage(uid, isMainAdmin: isMainAdmin)
          ? HangoutRules.applyAcceptRequest(h, targetUserId, now: now)
          : const Failure(NotAuthorizedFailure()),
      (_) => ref
          .read(hangoutRepositoryProvider)
          .acceptRequest(hangoutId: hangoutId, userId: targetUserId),
    );
  }

  Future<Result<void, HangoutFailure>?> rejectRequest(
    String hangoutId,
    String targetUserId,
  ) {
    final isMainAdmin = ref.read(isMainAdminProvider);
    return _updateMember(
      hangoutId,
      (h, uid) => h.canManage(uid, isMainAdmin: isMainAdmin)
          ? HangoutRules.applyRejectRequest(h, targetUserId)
          : const Failure(NotAuthorizedFailure()),
      (_) => ref
          .read(hangoutRepositoryProvider)
          .rejectRequest(hangoutId: hangoutId, userId: targetUserId),
    );
  }

  Future<Result<void, HangoutFailure>?> removeAttendee(
    String hangoutId,
    String targetUserId,
  ) {
    final now = ref.read(clockProvider)();
    final isMainAdmin = ref.read(isMainAdminProvider);
    return _updateMember(
      hangoutId,
      (h, uid) => h.canManage(uid, isMainAdmin: isMainAdmin)
          ? HangoutRules.applyRemoveAttendee(h, targetUserId, now: now)
          : const Failure(NotAuthorizedFailure()),
      (_) => ref
          .read(hangoutRepositoryProvider)
          .removeAttendee(hangoutId: hangoutId, userId: targetUserId),
    );
  }

  Future<Result<void, HangoutFailure>?> togglePlanItem(
    String hangoutId,
    String planId,
  ) {
    final now = ref.read(clockProvider)();
    return _updateMember(
      hangoutId,
      (h, uid) =>
          HangoutRules.applyTogglePlanParticipation(h, planId, uid, now: now),
      (uid) => ref
          .read(hangoutRepositoryProvider)
          .togglePlanItem(hangoutId: hangoutId, planId: planId, userId: uid),
      pendingKey: planPendingKey(hangoutId, planId),
    );
  }

  Future<Result<void, HangoutFailure>?> _updateMember(
    String hangoutId,
    Result<Hangout, HangoutFailure> Function(Hangout, String) applyLocal,
    Future<Result<Hangout, HangoutFailure>> Function(String) persist, {
    String? pendingKey,
  }) async {
    final pending = ref.read(pendingActionIdsProvider.notifier);
    final pendingIds = ref.read(pendingActionIdsProvider);
    final key = pendingKey ?? hangoutId;
    if (pendingIds.contains(key) ||
        (pendingKey != null && pendingIds.contains(hangoutId))) {
      return null;
    }

    final snapshot = state.valueOrNull;
    if (snapshot == null) return const Failure(HangoutNotFoundFailure());

    final idx = snapshot.indexWhere((h) => h.id == hangoutId);
    if (idx == -1) return const Failure(HangoutNotFoundFailure());

    final uid = ref.read(currentUserIdProvider);
    final local = applyLocal(snapshot[idx], uid);
    if (local case Failure(:final failure)) return Failure(failure);

    final optimistic = (local as Success<Hangout, HangoutFailure>).value;
    pending.add(key);
    state = AsyncData(_replaceAt(snapshot, idx, optimistic));

    try {
      final res = await persist(uid);
      switch (res) {
        case Success(:final value):
          final current = state.valueOrNull;
          if (current != null) {
            final i = current.indexWhere((h) => h.id == value.id);
            if (i != -1) state = AsyncData(_replaceAt(current, i, value));
          }
          return const Success(null);
        case Failure(:final failure):
          state = AsyncData(snapshot);
          return Failure(failure);
      }
    } catch (_) {
      state = AsyncData(snapshot);
      return const Failure(NetworkFailure());
    } finally {
      pending.remove(key);
    }
  }

  List<Hangout> _replaceAt(List<Hangout> list, int index, Hangout item) =>
      List.unmodifiable([...list]..[index] = item);
}

final hangoutsControllerProvider =
    AsyncNotifierProvider<HangoutsController, List<Hangout>>(
      HangoutsController.new,
    );
