import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/campus_presets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/entities/hangout.dart';
import 'attendee_avatar_stack.dart';
import 'spot_progress_pill.dart';

class HangoutCard extends StatelessWidget {
  const HangoutCard({
    super.key,
    required this.hangout,
    required this.currentUserId,
    required this.now,
    required this.onTap,
    required this.onJoin,
    required this.onLeave,
    this.isPending = false,
  });

  final Hangout hangout;
  final String currentUserId;
  final DateTime now;
  final bool isPending;
  final VoidCallback onTap;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final category = CampusPresets.categoryFor(hangout.category);
    final isJoined = hangout.isJoinedBy(currentUserId);
    final isFull = hangout.isFull;
    final isEnded = hangout.isEndedAt(now);
    final isLateClosed = hangout.isLateWindowClosedAt(now);
    final relative = isEnded
        ? 'Ended'
        : isLateClosed
        ? 'Join closed'
        : TimeFormatter.relativeBadge(hangout.startTime, now);
    final exact = TimeFormatter.exactLabel(hangout.startTime, now);
    final isSoon =
        !isEnded &&
        !isLateClosed &&
        hangout.startTime.difference(now).inMinutes <= 30;

    return Semantics(
      container: true,
      label:
          '${hangout.title} at ${hangout.place}, $relative, '
          '${isFull ? 'Full' : '${hangout.spotsLeft} spots left'}',
      child: Material(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isJoined
                    ? c.accentPrimary.withValues(alpha: 0.45)
                    : c.borderSubtle,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _pill(
                      c,
                      relative,
                      isEnded || isLateClosed
                          ? c.statusFull.withValues(alpha: 0.14)
                          : isSoon
                          ? c.accentPrimary.withValues(alpha: 0.12)
                          : c.bgSurfaceAlt,
                      isEnded || isLateClosed
                          ? c.textSecondary
                          : isSoon
                          ? c.accentPrimary
                          : c.textPrimary,
                      mono: true,
                    ),
                    const SizedBox(width: 8),
                    _categoryPill(c, category),
                    const SizedBox(width: 6),
                    _pill(
                      c,
                      hangout.feeLabel,
                      hangout.isPaid
                          ? c.statusLow.withValues(alpha: 0.14)
                          : c.statusOpen.withValues(alpha: 0.12),
                      hangout.isPaid ? c.statusLow : c.statusOpen,
                      mono: true,
                    ),
                    const Spacer(),
                    if (isEnded)
                      _pill(
                        c,
                        isJoined ? 'Recap ready' : 'Ended',
                        isJoined ? c.accentVolt : c.statusFull.withValues(alpha: 0.14),
                        isJoined ? c.accentVoltInk : c.textSecondary,
                      )
                    else if (isJoined)
                      _pill(c, "You're in", c.accentVolt, c.accentVoltInk)
                    else if (isFull)
                      _pill(
                        c,
                        'Full',
                        c.statusFull.withValues(alpha: 0.14),
                        c.textSecondary,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hangout.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardTitle(c),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: c.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${hangout.place} · $exact',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.body(c, fontSize: 13.5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: Image.network(
                          category.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: category.tint.withValues(alpha: 0.14),
                            alignment: Alignment.center,
                            child: Icon(
                              category.icon,
                              color: category.tint,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    AttendeeAvatarStack(attendeeIds: hangout.attendeeIds),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpotProgressPill(
                        joinedCount: hangout.joinedCount,
                        maxPeople: hangout.maxPeople,
                        isJoinedByMe: isJoined,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _buildCta(
                      c,
                      isJoined: isJoined,
                      isFull: isFull,
                      isEnded: isEnded,
                      isLateClosed: isLateClosed,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryPill(AppColors c, HangoutCategoryPreset cat) => Container(
    padding: const EdgeInsets.fromLTRB(5, 4, 10, 4),
    decoration: BoxDecoration(
      color: c.bgSurfaceAlt,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: cat.tint.withValues(alpha: 0.16),
            shape: BoxShape.circle,
          ),
          child: Icon(cat.icon, size: 12.5, color: cat.tint),
        ),
        const SizedBox(width: 6),
        Text(
          cat.label,
          style: AppTypography.label(c, fontSize: 11.5),
        ),
      ],
    ),
  );

  Widget _pill(
    AppColors c,
    String text,
    Color bg,
    Color fg, {
    bool mono = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: mono
          ? AppTypography.mono(fg, fontSize: 11.5)
          : AppTypography.label(c, fontSize: 11.5).copyWith(color: fg),
    ),
  );

  Widget _buildCta(
    AppColors c, {
    required bool isJoined,
    required bool isFull,
    required bool isEnded,
    required bool isLateClosed,
  }) {
    if (isEnded) {
      return ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppConstants.minTouchTarget,
          minWidth: 82,
        ),
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: isJoined ? c.textPrimary : c.bgSurfaceAlt,
            foregroundColor: isJoined ? c.bgCanvas : c.textSecondary,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          child: Text(
            isJoined ? 'Recap' : 'View',
            style: AppTypography.label(c, fontSize: 13.5).copyWith(
              color: isJoined ? c.bgCanvas : c.textSecondary,
            ),
          ),
        ),
      );
    }

    final disabled = isLateClosed || (!isJoined && isFull) || isPending;
    final label = isLateClosed
        ? 'Closed'
        : isJoined
        ? 'Leave'
        : isFull
        ? 'Full'
        : 'Join';
    final bg = isJoined
        ? Colors.transparent
        : isFull
        ? c.bgSurfaceAlt
        : c.accentPrimary;
    final fg = isJoined
        ? c.textPrimary
        : isFull
        ? c.statusFull
        : Colors.white;

    return Semantics(
      button: true,
      enabled: !disabled,
      label: isJoined
          ? 'Leave hangout'
          : isFull
          ? 'Hangout full'
          : 'Join hangout',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppConstants.minTouchTarget,
          minWidth: 82,
        ),
        child: TextButton(
          onPressed: disabled
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  isJoined ? onLeave() : onJoin();
                },
          style: TextButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: c.bgSurfaceAlt,
            disabledForegroundColor: c.statusFull,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
              side: isJoined
                  ? BorderSide(color: c.borderSubtle, width: 1.2)
                  : BorderSide.none,
            ),
          ),
          child: isPending
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              : Text(
                  label,
                  style: AppTypography.label(c, fontSize: 13.5)
                      .copyWith(color: disabled ? c.statusFull : fg),
                ),
        ),
      ),
    );
  }
}
