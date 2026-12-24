import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:praigo_hangouts/core/constants/app_constants.dart';
import 'package:praigo_hangouts/core/errors/hangout_failure.dart';
import 'package:praigo_hangouts/core/utils/result.dart';
import 'package:praigo_hangouts/features/hangouts/domain/entities/hangout.dart';
import 'package:praigo_hangouts/features/hangouts/domain/repositories/hangout_repository.dart';
import 'package:praigo_hangouts/features/hangouts/presentation/providers/hangout_providers.dart';
import 'package:praigo_hangouts/features/hangouts/presentation/providers/hangouts_controller.dart';

class _MockRepo extends Mock implements HangoutRepository {}

void main() {
  final now = DateTime(2026, 12, 21, 15, 0);

  late _MockRepo repo;
  late Hangout soon;
  late Hangout later;

  setUpAll(() {
    registerFallbackValue(
      Hangout(
        id: 'fallback',
        title: 'Fallback',
        place: 'Nescafe',
        startTime: now.add(const Duration(minutes: 30)),
        maxPeople: 4,
        hostId: 'u_host',
        hostName: 'Host',
        attendeeIds: const ['u_host'],
      ),
    );
  });

  setUp(() {
    repo = _MockRepo();
    soon = Hangout(
      id: 'h_soon',
      title: 'Chai break',
      place: 'Nescafe',
      startTime: now.add(const Duration(minutes: 20)),
      maxPeople: 3,
      hostId: 'u_ananya',
      hostName: 'Ananya',
      attendeeIds: const ['u_ananya', 'u_rohan'],
    );
    later = Hangout(
      id: 'h_later',
      title: 'Evening walk',
      place: 'SAC Steps',
      startTime: now.add(const Duration(hours: 2)),
      maxPeople: 4,
      hostId: 'u_kabir',
      hostName: 'Kabir',
      attendeeIds: const ['u_kabir'],
    );

    when(
      () => repo.fetchUpcomingHangouts(
        now: any(named: 'now'),
        offset: any(named: 'offset'),
        limit: any(named: 'limit'),
        includeEnded: any(named: 'includeEnded'),
      ),
    ).thenAnswer((_) async => Success([later, soon]));
  });

  ProviderContainer container() => ProviderContainer(
    overrides: [
      hangoutRepositoryProvider.overrideWithValue(repo),
      currentUserIdProvider.overrideWithValue('me_gaurav'),
      currentUserNameProvider.overrideWithValue('Gaurav'),
      clockProvider.overrideWithValue(() => now),
    ],
  );

  group('HangoutsController', () {
    test('returns feed sorted soonest first', () async {
      final c = container();
      addTearDown(c.dispose);

      final items = await c.read(hangoutsControllerProvider.future);
      expect(items.map((h) => h.id).toList(), ['h_soon', 'h_later']);
    });

    test('applies optimistic join and ignores double taps while pending', () async {
      final pending = Completer<Result<Hangout, HangoutFailure>>();
      when(
        () => repo.joinHangout(hangoutId: 'h_soon', userId: 'me_gaurav'),
      ).thenAnswer((_) => pending.future);

      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      final call = c.read(hangoutsControllerProvider.notifier).join('h_soon');

      final current = c
          .read(hangoutsControllerProvider)
          .valueOrNull!
          .firstWhere((h) => h.id == 'h_soon');
      expect(current.isJoinedBy('me_gaurav'), isTrue);
      expect(current.spotsLeft, 0);
      expect(c.read(pendingActionIdsProvider), contains('h_soon'));

      expect(
        await c.read(hangoutsControllerProvider.notifier).join('h_soon'),
        isNull,
      );

      pending.complete(
        Success(soon.copyWith(attendeeIds: [...soon.attendeeIds, 'me_gaurav'])),
      );
      expect((await call)?.isSuccess, isTrue);
      expect(c.read(pendingActionIdsProvider), isEmpty);
      verify(
        () => repo.joinHangout(hangoutId: 'h_soon', userId: 'me_gaurav'),
      ).called(1);
    });

    test('rolls back join on repo failure', () async {
      when(
        () => repo.joinHangout(hangoutId: 'h_soon', userId: 'me_gaurav'),
      ).thenAnswer(
        (_) async => const Failure(HangoutFullFailure('Just filled up!')),
      );

      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      final res = await c
          .read(hangoutsControllerProvider.notifier)
          .join('h_soon');

      expect(res?.failureOrNull, isA<HangoutFullFailure>());
      final after = c
          .read(hangoutsControllerProvider)
          .valueOrNull!
          .firstWhere((h) => h.id == 'h_soon');
      expect(after.isJoinedBy('me_gaurav'), isFalse);
      expect(after.spotsLeft, 1);
      expect(c.read(pendingActionIdsProvider), isEmpty);
    });

    test('rolls back leave if repo throws', () async {
      final joined = soon.copyWith(
        attendeeIds: const ['u_ananya', 'u_rohan', 'me_gaurav'],
      );
      when(
        () => repo.fetchUpcomingHangouts(
          now: any(named: 'now'),
          offset: any(named: 'offset'),
          limit: any(named: 'limit'),
          includeEnded: any(named: 'includeEnded'),
        ),
      ).thenAnswer((_) async => Success([joined]));
      when(
        () => repo.leaveHangout(hangoutId: 'h_soon', userId: 'me_gaurav'),
      ).thenThrow(Exception('boom'));

      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      final res = await c
          .read(hangoutsControllerProvider.notifier)
          .leave('h_soon');

      expect(res?.failureOrNull, isA<NetworkFailure>());
      final after = c.read(hangoutsControllerProvider).valueOrNull!.first;
      expect(after.isJoinedBy('me_gaurav'), isTrue);
      expect(after.spotsLeft, 0);
    });

    test('filters nextHour and joined lists', () async {
      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      c.read(hangoutFilterProvider.notifier).select(HangoutFilter.nextHour);
      expect(
        c.read(filteredHangoutsProvider).valueOrNull!.map((h) => h.id).toList(),
        ['h_soon'],
      );

      c.read(hangoutFilterProvider.notifier).select(HangoutFilter.joined);
      expect(c.read(filteredHangoutsProvider).valueOrNull!, isEmpty);
    });

    test('loadMore appends unique next page and clears hasMore on short page', () async {
      final firstPage = List.generate(
        AppConstants.feedPageSize,
        (i) => Hangout(
          id: 'p1_$i',
          title: 'Hangout $i',
          place: 'Nescafe',
          startTime: now.add(Duration(minutes: 10 + i)),
          maxPeople: 4,
          hostId: 'u_host',
          hostName: 'Ananya',
          attendeeIds: const ['u_host'],
        ),
      );
      final secondPage = [
        firstPage.last, // duplicate should be skipped
        Hangout(
          id: 'p2_extra',
          title: 'Extra hangout',
          place: 'SAC Steps',
          startTime: now.add(const Duration(minutes: 90)),
          maxPeople: 4,
          hostId: 'u_host',
          hostName: 'Ananya',
          attendeeIds: const ['u_host'],
        ),
      ];

      when(
        () => repo.fetchUpcomingHangouts(
          now: any(named: 'now'),
          offset: 0,
          limit: AppConstants.feedPageSize,
          includeEnded: any(named: 'includeEnded'),
        ),
      ).thenAnswer((_) async => Success(firstPage));
      when(
        () => repo.fetchUpcomingHangouts(
          now: any(named: 'now'),
          offset: AppConstants.feedPageSize,
          limit: AppConstants.feedPageSize,
          includeEnded: any(named: 'includeEnded'),
        ),
      ).thenAnswer((_) async => Success(secondPage));

      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      expect(c.read(hasMoreHangoutsProvider), isTrue);

      final res = await c.read(hangoutsControllerProvider.notifier).loadMore();
      expect(res?.isSuccess, isTrue);

      final all = c.read(hangoutsControllerProvider).valueOrNull!;
      expect(all.length, AppConstants.feedPageSize + 1);
      expect(all.last.id, 'p2_extra');
      expect(c.read(hasMoreHangoutsProvider), isFalse);
    });

    test('host can end hangout optimistically and Ended filter shows it', () async {
      final hosted = soon.copyWith(hostId: 'me_gaurav', hostName: 'Gaurav');
      when(
        () => repo.fetchUpcomingHangouts(
          now: any(named: 'now'),
          offset: any(named: 'offset'),
          limit: any(named: 'limit'),
          includeEnded: any(named: 'includeEnded'),
        ),
      ).thenAnswer((_) async => Success([hosted, later]));
      when(
        () => repo.endHangout(
          hangoutId: hosted.id,
          endedAt: any(named: 'endedAt'),
        ),
      ).thenAnswer((_) async => Success(hosted.copyWith(endedAt: now)));

      final c = container();
      addTearDown(c.dispose);
      await c.read(hangoutsControllerProvider.future);

      final res = await c
          .read(hangoutsControllerProvider.notifier)
          .endHangout(hosted.id);
      expect(res?.isSuccess, isTrue);

      c.read(hangoutFilterProvider.notifier).select(HangoutFilter.all);
      expect(
        c.read(filteredHangoutsProvider).valueOrNull!.map((h) => h.id).toList(),
        [later.id],
      );

      c.read(hangoutFilterProvider.notifier).select(HangoutFilter.ended);
      expect(
        c.read(filteredHangoutsProvider).valueOrNull!.map((h) => h.id).toList(),
        [hosted.id],
      );
    });
  });
}
