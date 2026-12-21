import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class SpotProgressPill extends StatelessWidget {
  const SpotProgressPill({
    super.key,
    required this.joinedCount,
    required this.maxPeople,
    required this.isJoinedByMe,
  });

  final int joinedCount;
  final int maxPeople;
  final bool isJoinedByMe;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spotsLeft = (maxPeople - joinedCount).clamp(0, maxPeople);
    final isFull = spotsLeft == 0;
    final ratio = maxPeople <= 0
        ? 1.0
        : (joinedCount / maxPeople).clamp(0.0, 1.0);

    final (dotColor, text) = isFull
        ? (c.statusFull, isJoinedByMe ? "Full · You're in" : 'Full')
        : spotsLeft == 1
        ? (c.statusLow, '1 spot left!')
        : (c.statusOpen, '$spotsLeft spots left');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  isFull ? c.textSecondary : dotColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 112,
          height: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Stack(
              children: [
                Container(color: c.bgSurfaceAlt),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ratio,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    color: dotColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
