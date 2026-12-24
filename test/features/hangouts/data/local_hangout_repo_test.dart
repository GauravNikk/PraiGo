import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/core/constants/app_constants.dart';
import 'package:praigo_hangouts/core/errors/hangout_failure.dart';
import 'package:praigo_hangouts/features/hangouts/data/datasources/local_storage_source.dart';
import 'package:praigo_hangouts/features/hangouts/data/repositories/mock_local_hangout_repository.dart';
import 'package:praigo_hangouts/features/hangouts/domain/entities/hangout.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 21, 15, 0);

  Future<MockLocalHangoutRepository> makeRepo() async =>
      MockLocalHangoutRepository(
        LocalStorageSource(await SharedPreferences.getInstance()),
        latency: Duration.zero,
        clock: () => now,
      );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('MockLocalHangoutRepository', () {
    test('seeds data and persists joins across repo instances', () async {
      final repo = await makeRepo();
      final items = (await repo.fetchUpcomingHangouts(now: now)).valueOrNull!;
      expect(items, isNotEmpty);

      final open = items.firstWhere((h) => !h.isFull);
      expect(
        (await repo.joinHangout(hangoutId: open.id, userId: 'me_gaurav'))
            .isSuccess,
        isTrue,
      );

      final freshRepo = await makeRepo();
      final reloaded = (await freshRepo.fetchUpcomingHangouts(now: now))
          .valueOrNull!;
      expect(
        reloaded.firstWhere((h) => h.id == open.id).isJoinedBy('me_gaurav'),
        isTrue,
      );
    });

    test('falls back to seed data on broken JSON', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.hangoutsStorageKey: '{bad json',
      });

      final repo = await makeRepo();
      final res = await repo.fetchUpcomingHangouts(now: now);
      expect(res.isSuccess, isTrue);
      expect(res.valueOrNull, isNotEmpty);
    });

    test('blocks joining once a created hangout fills up', () async {
      final repo = await makeRepo();
      await repo.fetchUpcomingHangouts(now: now);

      await repo.createHangout(
        Hangout(
          id: 'tiny_chai',
          title: 'Two-person espresso run',
          place: 'Nescafe',
          startTime: now.add(const Duration(minutes: 25)),
          maxPeople: 2,
          hostId: 'u_host',
          hostName: 'Ananya',
          attendeeIds: const ['u_host'],
        ),
      );

      final first = await repo.joinHangout(
        hangoutId: 'tiny_chai',
        userId: 'u_one',
      );
      expect(first.valueOrNull!.isFull, isTrue);

      final second = await repo.joinHangout(
        hangoutId: 'tiny_chai',
        userId: 'u_two',
      );
      expect(second.failureOrNull, isA<HangoutFullFailure>());
    });

    test('paginates with offset and limit', () async {
      final repo = await makeRepo();
      final page1 = (await repo.fetchUpcomingHangouts(
        now: now,
        offset: 0,
        limit: 2,
      )).valueOrNull!;
      final page2 = (await repo.fetchUpcomingHangouts(
        now: now,
        offset: 2,
        limit: 2,
      )).valueOrNull!;

      expect(page1.length, 2);
      expect(page2.length, 2);
      expect(
        page1.map((h) => h.id).toSet().intersection(page2.map((h) => h.id).toSet()),
        isEmpty,
      );
    });
  });
}
