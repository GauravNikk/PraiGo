import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/core/theme/app_theme.dart';
import 'package:praigo_hangouts/features/hangouts/domain/entities/hangout.dart';
import 'package:praigo_hangouts/features/hangouts/presentation/widgets/hangout_card.dart';

void main() {
  final now = DateTime(2026, 12, 21, 15, 0);

  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );

  group('HangoutCard', () {
    testWidgets('shows Join and last-spot warning when 1 spot remains', (
      tester,
    ) async {
      var joins = 0;
      await tester.pumpWidget(
        wrap(
          HangoutCard(
            hangout: Hangout(
              id: 'h1',
              title: 'Chai at Nescafe',
              place: 'Nescafe',
              startTime: now.add(const Duration(minutes: 20)),
              maxPeople: 3,
              hostId: 'u_ananya',
              hostName: 'Ananya',
              attendeeIds: const ['u_ananya', 'u_rohan'],
            ),
            currentUserId: 'me_gaurav',
            now: now,
            onTap: () {},
            onJoin: () => joins++,
            onLeave: () {},
          ),
        ),
      );

      expect(find.text('1 spot left!'), findsOneWidget);
      await tester.tap(find.text('Join'));
      await tester.pump();
      expect(joins, 1);
    });

    testWidgets('disables Join when full and not joined', (tester) async {
      var joins = 0;
      await tester.pumpWidget(
        wrap(
          HangoutCard(
            hangout: Hangout(
              id: 'h_full',
              title: 'DSA study sprint',
              place: 'Library Lawns',
              startTime: now.add(const Duration(minutes: 45)),
              maxPeople: 2,
              hostId: 'u_tanya',
              hostName: 'Tanya',
              attendeeIds: const ['u_tanya', 'u_priya'],
              category: 'study',
            ),
            currentUserId: 'me_gaurav',
            now: now,
            onTap: () {},
            onJoin: () => joins++,
            onLeave: () {},
          ),
        ),
      );

      expect(tester.widget<TextButton>(find.byType(TextButton)).onPressed, isNull);
      await tester.tap(find.byType(TextButton));
      await tester.pump();
      expect(joins, 0);
    });

    testWidgets('allows Leave on a full hangout when already joined', (
      tester,
    ) async {
      var leaves = 0;
      await tester.pumpWidget(
        wrap(
          HangoutCard(
            hangout: Hangout(
              id: 'h_full_joined',
              title: 'Sunset campus walk',
              place: 'SAC Steps',
              startTime: now.add(const Duration(minutes: 50)),
              maxPeople: 2,
              hostId: 'u_tanya',
              hostName: 'Tanya',
              attendeeIds: const ['u_tanya', 'me_gaurav'],
              category: 'walk',
            ),
            currentUserId: 'me_gaurav',
            now: now,
            onTap: () {},
            onJoin: () {},
            onLeave: () => leaves++,
          ),
        ),
      );

      expect(find.text("Full · You're in"), findsOneWidget);
      await tester.tap(find.text('Leave'));
      await tester.pump();
      expect(leaves, 1);
    });
  });
}
