import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/core/errors/hangout_failure.dart';
import 'package:praigo_hangouts/core/utils/result.dart';
import 'package:praigo_hangouts/features/hangouts/domain/entities/hangout.dart';
import 'package:praigo_hangouts/features/hangouts/domain/rules/hangout_rules.dart';

void main() {
  final now = DateTime(2026, 12, 21, 15, 0);

  Hangout hangout({
    String id = 'h1',
    int maxPeople = 4,
    List<String> attendees = const ['u_host', 'u_two'],
    Duration offset = const Duration(minutes: 30),
  }) => Hangout(
    id: id,
    title: 'Chai at Nescafe',
    place: 'Nescafe',
    startTime: now.add(offset),
    maxPeople: maxPeople,
    hostId: 'u_host',
    hostName: 'Ananya',
    attendeeIds: attendees,
  );

  group('applyJoin', () {
    test('adds user, drops spotsLeft, leaves original untouched', () {
      final before = hangout(maxPeople: 4, attendees: ['u_host', 'u_two']);
      final res = HangoutRules.applyJoin(before, 'u_new');

      expect(res, isA<Success<Hangout, HangoutFailure>>());
      expect(res.valueOrNull!.attendeeIds, ['u_host', 'u_two', 'u_new']);
      expect(res.valueOrNull!.spotsLeft, 1);
      expect(before.spotsLeft, 2);
    });

    test('rejects when full', () {
      final full = hangout(maxPeople: 2, attendees: ['u_host', 'u_two']);
      final res = HangoutRules.applyJoin(full, 'u_late');

      expect(res.failureOrNull, isA<HangoutFullFailure>());
      expect(full.attendeeIds.length, 2);
    });

    test('rejects duplicate join', () {
      final h = hangout(maxPeople: 4, attendees: ['u_host', 'me']);
      expect(
        HangoutRules.applyJoin(h, 'me').failureOrNull,
        isA<AlreadyJoinedFailure>(),
      );
    });

    test('returns AlreadyJoined even if full', () {
      final full = hangout(maxPeople: 2, attendees: ['u_host', 'me']);
      expect(
        HangoutRules.applyJoin(full, 'me').failureOrNull,
        isA<AlreadyJoinedFailure>(),
      );
    });
  });

  group('applyLeave', () {
    test('removes user and reopens a full hangout', () {
      final full = hangout(maxPeople: 2, attendees: ['u_host', 'me']);
      final res = HangoutRules.applyLeave(full, 'me');

      expect(res.valueOrNull!.attendeeIds, ['u_host']);
      expect(res.valueOrNull!.spotsLeft, 1);
      expect(res.valueOrNull!.isFull, isFalse);
      expect(full.attendeeIds.length, 2);
    });

    test('fails if user never joined', () {
      final h = hangout(attendees: ['u_host']);
      expect(
        HangoutRules.applyLeave(h, 'u_stranger').failureOrNull,
        isA<NotJoinedFailure>(),
      );
    });
  });

  group('create & validation', () {
    test('trims fields and adds host as first attendee', () {
      final res = HangoutRules.buildNewHangout(
        id: 'new_1',
        title: '  Evening Maggi  ',
        place: '  Main Canteen ',
        startTime: now.add(const Duration(minutes: 30)),
        maxPeople: 4,
        hostId: 'me_gaurav',
        hostName: 'Gaurav',
        category: 'food',
        now: now,
      );

      final created = res.valueOrNull!;
      expect(created.title, 'Evening Maggi');
      expect(created.place, 'Main Canteen');
      expect(created.attendeeIds, ['me_gaurav']);
      expect(created.spotsLeft, 3);
      expect(created.isHostedBy('me_gaurav'), isTrue);
    });

    test('catches bad title, place, time, and maxPeople', () {
      expect(
        HangoutRules.validateCreateInput(
          title: 'Hi',
          place: 'Nescafe',
          startTime: now.add(const Duration(minutes: 30)),
          maxPeople: 4,
          now: now,
        ).failureOrNull?.field,
        'title',
      );
      expect(
        HangoutRules.validateCreateInput(
          title: 'Chai run',
          place: ' ',
          startTime: now.add(const Duration(minutes: 30)),
          maxPeople: 4,
          now: now,
        ).failureOrNull?.field,
        'place',
      );
      expect(
        HangoutRules.validateCreateInput(
          title: 'Chai run',
          place: 'Nescafe',
          startTime: now.add(const Duration(minutes: 1)),
          maxPeople: 4,
          now: now,
        ).failureOrNull?.field,
        'startTime',
      );
      expect(
        HangoutRules.validateCreateInput(
          title: 'Chai run',
          place: 'Nescafe',
          startTime: now.add(const Duration(minutes: 30)),
          maxPeople: 1,
          now: now,
        ).failureOrNull?.field,
        'maxPeople',
      );
      expect(
        HangoutRules.validateCreateInput(
          title: 'Chai run',
          place: 'Nescafe',
          startTime: now.add(const Duration(minutes: 30)),
          maxPeople: 21,
          now: now,
        ).failureOrNull?.field,
        'maxPeople',
      );
    });
  });

  group('window & sort', () {
    test('respects grace buffer and excludes old or far-future items', () {
      expect(
        HangoutRules.isUpcomingWithinWindow(
          hangout(offset: const Duration(minutes: -10)),
          now,
        ),
        isTrue,
      );
      expect(
        HangoutRules.isUpcomingWithinWindow(
          hangout(offset: const Duration(minutes: 45)),
          now,
        ),
        isTrue,
      );
      expect(
        HangoutRules.isUpcomingWithinWindow(
          hangout(offset: const Duration(minutes: -20)),
          now,
        ),
        isFalse,
      );
      expect(
        HangoutRules.isUpcomingWithinWindow(
          hangout(offset: const Duration(hours: 7)),
          now,
        ),
        isFalse,
      );
    });

    test('sorts soonest first', () {
      final sorted = HangoutRules.sortChronologically([
        hangout(id: 'late', offset: const Duration(hours: 2)),
        hangout(id: 'early', offset: const Duration(minutes: 15)),
        hangout(id: 'mid', offset: const Duration(minutes: 45)),
      ]);
      expect(sorted.map((h) => h.id).toList(), ['early', 'mid', 'late']);
    });
  });
}
