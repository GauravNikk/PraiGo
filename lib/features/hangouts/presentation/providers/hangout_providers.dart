import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/result.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/local_storage_source.dart';
import '../../data/repositories/mock_local_hangout_repository.dart';
import '../../data/repositories/supabase_hangout_repository.dart';
import '../../domain/entities/hangout.dart';
import '../../domain/repositories/hangout_repository.dart';
import '../../domain/rules/hangout_rules.dart';
import 'hangouts_controller.dart';

enum HangoutFilter {
  all('All'),
  nextHour('Next 1 hr'),
  joined('Joined'),
  ended('Ended');

  const HangoutFilter(this.label);
  final String label;
}

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider.'),
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final currentUserIdProvider = Provider<String>((ref) {
  final profile = ref.watch(authControllerProvider).valueOrNull;
  if (profile != null) return profile.id;
  if (AppEnv.hasValidSupabaseConfig) {
    final user = Supabase.instance.client.auth.currentUser;
    if (user != null) return user.id;
  }
  return AppConstants.mockCurrentUserId;
});

final currentUserNameProvider = Provider<String>((ref) {
  final profile = ref.watch(authControllerProvider).valueOrNull;
  if (profile != null && profile.name.trim().isNotEmpty) return profile.name;
  if (AppEnv.hasValidSupabaseConfig) {
    final name = Supabase.instance.client.auth.currentUser?.userMetadata?['name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
  }
  return AppConstants.mockCurrentUserName;
});

final isMainAdminProvider = Provider<bool>((ref) {
  final email = ref.watch(authControllerProvider).valueOrNull?.email;
  if (email == null) return false;
  return AppConstants.mainAdminEmails.contains(email.trim().toLowerCase());
});

final hangoutRepositoryProvider = Provider<HangoutRepository>((ref) {
  if (AppEnv.hasValidSupabaseConfig) {
    return SupabaseHangoutRepository(Supabase.instance.client);
  }
  return MockLocalHangoutRepository(
    LocalStorageSource(ref.watch(sharedPreferencesProvider)),
  );
});

class HangoutFilterNotifier extends Notifier<HangoutFilter> {
  @override
  HangoutFilter build() => HangoutFilter.all;

  void select(HangoutFilter filter) => state = filter;
}

final hangoutFilterProvider =
    NotifierProvider<HangoutFilterNotifier, HangoutFilter>(
      HangoutFilterNotifier.new,
    );

class PendingActionIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String id) => state = Set.unmodifiable({...state, id});

  void remove(String id) {
    if (!state.contains(id)) return;
    state = Set.unmodifiable(state.where((e) => e != id));
  }
}

final pendingActionIdsProvider =
    NotifierProvider<PendingActionIdsNotifier, Set<String>>(
      PendingActionIdsNotifier.new,
    );

final hasMoreHangoutsProvider = StateProvider<bool>((ref) => false);
final isLoadingMoreHangoutsProvider = StateProvider<bool>((ref) => false);

final activeHangoutCountProvider = FutureProvider<int?>((ref) async {
  final res = await ref
      .read(hangoutRepositoryProvider)
      .fetchActiveCount(now: ref.read(clockProvider)());
  return switch (res) {
    Success(:final value) => value,
    Failure() => null,
  };
});

final endedHangoutsProvider = FutureProvider<List<Hangout>>((ref) async {
  final res = await ref
      .read(hangoutRepositoryProvider)
      .fetchEndedHangouts(now: ref.read(clockProvider)());
  return switch (res) {
    Success(:final value) => value,
    Failure(:final failure) => throw failure,
  };
});

final filteredHangoutsProvider = Provider<AsyncValue<List<Hangout>>>((ref) {
  final filter = ref.watch(hangoutFilterProvider);
  if (filter == HangoutFilter.ended) {
    return ref.watch(endedHangoutsProvider);
  }

  final feed = ref.watch(hangoutsControllerProvider);
  final userId = ref.watch(currentUserIdProvider);
  final now = ref.watch(clockProvider)();

  return feed.whenData((items) {
    return switch (filter) {
      HangoutFilter.all => HangoutRules.sortChronologically(
        items.where((h) => !h.isEndedAt(now)),
      ),
      HangoutFilter.nextHour => HangoutRules.sortChronologically(
        items.where(
          (h) =>
              !h.isEndedAt(now) &&
              HangoutRules.isUpcomingWithinWindow(
                h,
                now,
                window: AppConstants.nextHourWindow,
              ),
        ),
      ),
      HangoutFilter.joined => HangoutRules.sortChronologically(
        items.where((h) => !h.isEndedAt(now) && h.isJoinedBy(userId)),
      ),
      HangoutFilter.ended => const <Hangout>[],
    };
  });
});

final hangoutByIdProvider = Provider.family<Hangout?, String>((ref, id) {
  final items = ref.watch(hangoutsControllerProvider).valueOrNull;
  if (items != null) {
    for (final h in items) {
      if (h.id == id) return h;
    }
  }
  final ended = ref.watch(endedHangoutsProvider).valueOrNull;
  if (ended != null) {
    for (final h in ended) {
      if (h.id == id) return h;
    }
  }
  final history = ref.watch(userHistoryProvider).valueOrNull;
  if (history != null) {
    for (final h in history) {
      if (h.id == id) return h;
    }
  }
  return null;
});

// Keyed by comma-joined sorted IDs so Riverpod family equality is stable.
final attendeeProfilesProvider =
    FutureProvider.family<Map<String, UserProfile>, String>((ref, idsKey) async {
      if (!AppEnv.hasValidSupabaseConfig || idsKey.trim().isEmpty) {
        return const {};
      }
      final ids = idsKey
          .split(',')
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
      if (ids.isEmpty) return const {};

      try {
        final rows = await Supabase.instance.client
            .from('profiles')
            .select('id, name, email, avatar_url')
            .inFilter('id', ids);

        final map = <String, UserProfile>{};
        for (final row in rows) {
          final id = row['id']?.toString();
          if (id == null) continue;
          map[id] = UserProfile(
            id: id,
            name: (row['name'] as String?)?.trim().isNotEmpty == true
                ? (row['name'] as String).trim()
                : 'Student',
            email: (row['email'] as String?) ?? '',
            avatarUrl: row['avatar_url'] as String?,
          );
        }
        return map;
      } catch (_) {
        return const {};
      }
    });

final userProfileByIdProvider = FutureProvider.family<UserProfile?, String>((
  ref,
  userId,
) async {
  if (userId.trim().isEmpty) return null;

  final me = ref.watch(authControllerProvider).valueOrNull;
  if (me != null && me.id == userId) return me;

  if (!AppEnv.hasValidSupabaseConfig) return null;
  try {
    final row = await Supabase.instance.client
        .from('profiles')
        .select('id, name, email, avatar_url')
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return UserProfile(
      id: row['id'].toString(),
      name: (row['name'] as String?)?.trim().isNotEmpty == true
          ? (row['name'] as String).trim()
          : 'Student',
      email: (row['email'] as String?) ?? '',
      avatarUrl: row['avatar_url'] as String?,
    );
  } catch (_) {
    return null;
  }
});

final userHangoutStatsProvider =
    FutureProvider.family<({int hosted, int joined}), String>((
      ref,
      userId,
    ) async {
      if (userId.trim().isEmpty) return (hosted: 0, joined: 0);

      if (AppEnv.hasValidSupabaseConfig) {
        try {
          final hostedRows = await Supabase.instance.client
              .from('hangouts')
              .select('id')
              .eq('host_id', userId);
          final joinedRows = await Supabase.instance.client
              .from('hangout_attendees')
              .select('hangout_id')
              .eq('user_id', userId);
          return (hosted: hostedRows.length, joined: joinedRows.length);
        } catch (_) {
          // Fall back to currently loaded hangouts.
        }
      }

      final loaded = ref.watch(hangoutsControllerProvider).valueOrNull ?? const [];
      return (
        hosted: loaded.where((h) => h.isHostedBy(userId)).length,
        joined: loaded.where((h) => h.isJoinedBy(userId)).length,
      );
    });

String maskEmail(String email) {
  final parts = email.split('@');
  if (parts.length != 2 || parts[0].isEmpty) return email;
  final local = parts[0];
  final prefix = local.length <= 2 ? local[0] : local.substring(0, 2);
  return '$prefix***@${parts[1]}';
}

final userHistoryProvider = FutureProvider<List<Hangout>>((ref) async {
  // Watch feed controller so history refreshes whenever plans change/end/delete.
  ref.watch(hangoutsControllerProvider);
  final userId = ref.watch(currentUserIdProvider);
  final isMainAdmin = ref.watch(isMainAdminProvider);
  final res = await ref
      .read(hangoutRepositoryProvider)
      .fetchHistoryHangouts(userId: userId, isMainAdmin: isMainAdmin);
  return switch (res) {
    Success(:final value) => value,
    Failure(:final failure) => throw failure,
  };
});
