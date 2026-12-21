import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../providers/hangout_providers.dart';

class TimeWindowFilterBar extends StatelessWidget {
  const TimeWindowFilterBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.totalCount = 0,
    this.joinedCount = 0,
  });

  final HangoutFilter selected;
  final ValueChanged<HangoutFilter> onSelected;
  final int totalCount;
  final int joinedCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (final filter in HangoutFilter.values) ...[
            _buildPill(c, filter),
            if (filter != HangoutFilter.values.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildPill(AppColors c, HangoutFilter filter) {
    final active = selected == filter;
    final badge = switch (filter) {
      HangoutFilter.all when totalCount > 0 => '$totalCount',
      HangoutFilter.joined when joinedCount > 0 => '$joinedCount',
      _ => null,
    };

    return Semantics(
      button: true,
      selected: active,
      label: filter.label,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onSelected(filter);
        },
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: AppConstants.fastAnimation,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(
            minHeight: AppConstants.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: active ? c.textPrimary : c.bgSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? c.textPrimary : c.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                filter.label,
                style: AppTypography.label(c, fontSize: 13.5).copyWith(
                  color: active ? c.bgCanvas : c.textPrimary,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: active ? c.accentVolt : c.bgSurfaceAlt,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: AppTypography.mono(
                      active ? c.accentVoltInk : c.textSecondary,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
