import '../../domain/entities/hangout.dart';

class MockSeedData {
  MockSeedData._();

  static List<Hangout> generate({DateTime? now}) {
    final t = now ?? DateTime.now();
    return List.unmodifiable([
      Hangout(
        id: 'seed_chai_nescafe',
        title: 'Chai & gossip break at Nescafe',
        place: 'Nescafe',
        startTime: t.add(const Duration(minutes: 18)),
        maxPeople: 4,
        hostId: 'u_ananya',
        hostName: 'Ananya',
        attendeeIds: const ['u_ananya', 'u_rohan', 'u_meera'],
        category: 'chai',
      ),
      Hangout(
        id: 'seed_basketball_3v3',
        title: 'Quick 3v3 pickup basketball',
        place: 'Basketball Court',
        startTime: t.add(const Duration(minutes: 42)),
        maxPeople: 6,
        hostId: 'u_kabir',
        hostName: 'Kabir',
        attendeeIds: const ['u_kabir', 'u_arjun', 'u_dev'],
        category: 'sports',
      ),
      Hangout(
        id: 'seed_dsa_study',
        title: 'Graphs & DP sprint before quiz',
        place: 'Library Lawns',
        startTime: t.add(const Duration(minutes: 75)),
        maxPeople: 4,
        hostId: 'u_tanya',
        hostName: 'Tanya',
        attendeeIds: const ['u_tanya', 'u_priya', 'u_sara', 'u_nikhil'],
        category: 'study',
      ),
      Hangout(
        id: 'seed_sunset_walk',
        title: 'Golden hour loop around main gate',
        place: 'SAC Steps',
        startTime: t.add(const Duration(hours: 2, minutes: 5)),
        maxPeople: 5,
        hostId: 'u_riya',
        hostName: 'Riya',
        attendeeIds: const ['u_riya', 'u_sid'],
        category: 'walk',
      ),
      Hangout(
        id: 'seed_maggi_run',
        title: 'Late-evening Maggi & cold coffee',
        place: 'Main Canteen',
        startTime: t.add(const Duration(hours: 3, minutes: 20)),
        maxPeople: 6,
        hostId: 'u_rohan',
        hostName: 'Rohan',
        attendeeIds: const ['u_rohan', 'u_ananya'],
        category: 'food',
      ),
    ]);
  }
}
