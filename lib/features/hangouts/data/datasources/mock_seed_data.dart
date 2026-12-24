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
        pendingRequestIds: const ['u_dev'],
        category: 'chai',
        plans: [
          HangoutPlanItem(
            id: 'p_chai_1',
            title: 'Adrak chai & cold coffee round',
            type: 'chai',
            participantIds: const ['u_ananya', 'u_rohan', 'u_meera'],
            isPaid: true,
            feeAmount: 40,
          ),
          HangoutPlanItem(
            id: 'p_chai_2',
            title: 'Weekend hackathon idea pitch',
            type: 'discussion',
            participantIds: const ['u_ananya', 'u_meera'],
          ),
        ],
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
        isPaid: true,
        feeAmount: 50,
        plans: [
          HangoutPlanItem(
            id: 'p_bball_1',
            title: 'Warmup shootout (10m)',
            type: 'game',
            participantIds: const ['u_kabir', 'u_arjun'],
          ),
          HangoutPlanItem(
            id: 'p_bball_2',
            title: 'Best-of-3 half court games',
            type: 'game',
            participantIds: const ['u_kabir', 'u_arjun', 'u_dev'],
          ),
        ],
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
        plans: [
          HangoutPlanItem(
            id: 'p_dsa_1',
            title: 'Dijkstra & BFS problem set',
            type: 'discussion',
            participantIds: const ['u_tanya', 'u_priya'],
          ),
        ],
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
      // Recently ended hangout so the Ended tab & Recap flow work immediately
      Hangout(
        id: 'seed_ended_morning_chai',
        title: 'Morning filter coffee & standup',
        place: 'Nescafe',
        startTime: t.subtract(const Duration(hours: 2)),
        duration: const Duration(minutes: 45),
        endedAt: t.subtract(const Duration(minutes: 70)),
        maxPeople: 4,
        hostId: 'me_gaurav',
        hostName: 'Gaurav',
        attendeeIds: const ['me_gaurav', 'u_ananya', 'u_rohan'],
        category: 'chai',
        plans: [
          HangoutPlanItem(
            id: 'p_end_1',
            title: 'Filter coffee round',
            type: 'chai',
            participantIds: const ['me_gaurav', 'u_ananya', 'u_rohan'],
          ),
          HangoutPlanItem(
            id: 'p_end_2',
            title: 'Demo prep feedback',
            type: 'discussion',
            participantIds: const ['me_gaurav', 'u_ananya'],
          ),
        ],
      ),
    ]);
  }
}
