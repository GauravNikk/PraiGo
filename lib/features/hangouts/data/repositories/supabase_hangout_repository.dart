import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/hangout.dart';
import '../../domain/repositories/hangout_repository.dart';
import '../models/hangout_dto.dart';

class SupabaseHangoutRepository implements HangoutRepository {
  const SupabaseHangoutRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Result<List<Hangout>, HangoutFailure>> fetchUpcomingHangouts({
    DateTime? now,
    int offset = 0,
    int limit = AppConstants.feedPageSize,
    bool includeEnded = false,
  }) async {
    try {
      final t = now ?? DateTime.now();
      final earliest = includeEnded
          ? t.subtract(AppConstants.endedLookbackWindow)
          : t.subtract(AppConstants.defaultHangoutDuration * 2);

      final rows = await _client
          .from('hangouts')
          .select('*, hangout_attendees(user_id)')
          .gte('start_time', earliest.toUtc().toIso8601String())
          .lte(
            'start_time',
            t.add(AppConstants.upcomingWindow).toUtc().toIso8601String(),
          )
          .order('start_time', ascending: true)
          .order('id', ascending: true)
          .range(offset, offset + limit - 1);

      final items = rows
          .map((r) => HangoutDto.fromSupabaseRow(r).toEntity())
          .toList(growable: false);
      return Success(items);
    } catch (_) {
      return const Failure(
        NetworkFailure('Could not load hangouts from server.'),
      );
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> createHangout(Hangout h) async {
    try {
      await _client.rpc<void>(
        'create_hangout_with_host',
        params: {
          'p_id': h.id,
          'p_title': h.title,
          'p_place': h.place,
          'p_category': h.category,
          'p_start_time': h.startTime.toUtc().toIso8601String(),
          'p_max_people': h.maxPeople,
          'p_host_id': h.hostId,
          'p_host_name': h.hostName,
          'p_duration_minutes': h.duration.inMinutes,
          'p_plans': HangoutDto.serializePlans(h.plans),
        },
      );
      return Success(h);
    } on PostgrestException catch (e) {
      return Failure(_mapError(e));
    } catch (_) {
      return const Failure(NetworkFailure('Could not create hangout.'));
    }
  }

  @override
  Future<Result<Hangout, HangoutFailure>> joinHangout({
    required String hangoutId,
    required String userId,
  }) => _rpc(
    'join_hangout',
    {'p_hangout_id': hangoutId, 'p_user_id': userId},
    hangoutId,
    'Could not join hangout.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> leaveHangout({
    required String hangoutId,
    required String userId,
  }) => _rpc(
    'leave_hangout',
    {'p_hangout_id': hangoutId, 'p_user_id': userId},
    hangoutId,
    'Could not leave hangout.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> endHangout({
    required String hangoutId,
    required DateTime endedAt,
  }) => _rpc(
    'end_hangout',
    {'p_hangout_id': hangoutId},
    hangoutId,
    'Could not end hangout.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> acceptRequest({
    required String hangoutId,
    required String userId,
  }) => _rpc(
    'accept_hangout_request',
    {'p_hangout_id': hangoutId, 'p_user_id': userId},
    hangoutId,
    'Could not accept request.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> rejectRequest({
    required String hangoutId,
    required String userId,
  }) => _rpc(
    'reject_hangout_request',
    {'p_hangout_id': hangoutId, 'p_user_id': userId},
    hangoutId,
    'Could not decline request.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> removeAttendee({
    required String hangoutId,
    required String userId,
  }) => _rpc(
    'remove_hangout_attendee',
    {'p_hangout_id': hangoutId, 'p_user_id': userId},
    hangoutId,
    'Could not remove member.',
  );

  @override
  Future<Result<Hangout, HangoutFailure>> togglePlanItem({
    required String hangoutId,
    required String planId,
    required String userId,
  }) => _rpc(
    'toggle_plan_participant',
    {'p_hangout_id': hangoutId, 'p_plan_id': planId, 'p_user_id': userId},
    hangoutId,
    'Could not update activity.',
  );

  Future<Result<Hangout, HangoutFailure>> _rpc(
    String fn,
    Map<String, dynamic> params,
    String hangoutId,
    String fallback,
  ) async {
    try {
      await _client.rpc<void>(fn, params: params);
      return await _fetchById(hangoutId);
    } on PostgrestException catch (e) {
      return Failure(_mapError(e));
    } catch (_) {
      return Failure(NetworkFailure(fallback));
    }
  }

  Future<Result<Hangout, HangoutFailure>> _fetchById(String id) async {
    final row = await _client
        .from('hangouts')
        .select('*, hangout_attendees(user_id)')
        .eq('id', id)
        .maybeSingle();

    if (row == null) return const Failure(HangoutNotFoundFailure());
    return Success(HangoutDto.fromSupabaseRow(row).toEntity());
  }

  HangoutFailure _mapError(PostgrestException e) {
    final msg = e.message;
    if (msg.contains('hangout_full')) {
      return const HangoutFullFailure('Just filled up! Try another hangout.');
    }
    if (msg.contains('hangout_ended')) return const HangoutEndedFailure();
    if (msg.contains('late_window_closed')) {
      return const LateWindowClosedFailure();
    }
    if (msg.contains('already_joined')) return const AlreadyJoinedFailure();
    if (msg.contains('not_joined')) return const NotJoinedFailure();
    if (msg.contains('hangout_not_found')) return const HangoutNotFoundFailure();
    if (msg.contains('cannot_remove_host')) {
      return const ValidationFailure('Host cannot be removed.');
    }
    return NetworkFailure(
      msg.isNotEmpty ? msg : 'Server error. Try again.',
    );
  }
}
