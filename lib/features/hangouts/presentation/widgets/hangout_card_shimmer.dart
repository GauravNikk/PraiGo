import 'package:flutter/material.dart';
import 'package:shimmer_ui/shimmer_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/hangout.dart';
import 'hangout_card.dart';

class HangoutCardShimmer extends StatelessWidget {
  const HangoutCardShimmer({super.key});

  static final _placeholderTime = DateTime(2026, 12, 21, 16, 30);

  static final _placeholderHangout = Hangout(
    id: 'skeleton_hangout',
    title: 'Chai & gossip break at Nescafe',
    place: 'Nescafe',
    startTime: _placeholderTime.add(const Duration(minutes: 25)),
    maxPeople: 5,
    hostId: 'u_ananya',
    hostName: 'Ananya',
    attendeeIds: const ['u_ananya', 'u_rohan', 'u_meera'],
    category: 'chai',
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AutoShimmerItem(
      isLoading: true,
      direction: AutoShimmerDirection.diagonal,
      baseColor: c.bgSurfaceAlt,
      highlightColor: c.bgSurface,
      borderRadius: BorderRadius.circular(10),
      semanticLabel: 'Loading hangout',
      child: HangoutCard(
        hangout: _placeholderHangout,
        currentUserId: 'skeleton_viewer',
        now: _placeholderTime,
        onTap: () {},
        onJoin: () {},
        onLeave: () {},
      ),
    );
  }
}
