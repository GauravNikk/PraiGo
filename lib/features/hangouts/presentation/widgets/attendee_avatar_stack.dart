import 'package:flutter/material.dart';

import '../../../../core/constants/campus_presets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class AttendeeAvatarStack extends StatelessWidget {
  const AttendeeAvatarStack({
    super.key,
    required this.attendeeIds,
    this.maxVisible = 3,
    this.size = 28,
  });

  final List<String> attendeeIds;
  final int maxVisible;
  final double size;

  static const _palette = [
    Color(0xFFFF5733),
    Color(0xFF3B82F6),
    Color(0xFF16A34A),
    Color(0xFF8B5CF6),
    Color(0xFFD97706),
    Color(0xFFEC4899),
  ];

  @override
  Widget build(BuildContext context) {
    if (attendeeIds.isEmpty) return const SizedBox.shrink();

    final c = context.colors;
    final visible = attendeeIds.take(maxVisible).toList(growable: false);
    final overflow = attendeeIds.length - visible.length;
    final step = size * 0.68;
    final count = visible.length + (overflow > 0 ? 1 : 0);

    return SizedBox(
      width: size + (count - 1) * step,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: i * step,
              child: _circle(
                context,
                _initials(visible[i]),
                _palette[visible[i].hashCode.abs() % _palette.length],
                Colors.white,
                c.bgSurface,
                mono: false,
              ),
            ),
          if (overflow > 0)
            Positioned(
              left: visible.length * step,
              child: _circle(
                context,
                '+$overflow',
                c.bgSurfaceAlt,
                c.textPrimary,
                c.bgSurface,
                mono: true,
              ),
            ),
        ],
      ),
    );
  }

  Widget _circle(
    BuildContext context,
    String text,
    Color bg,
    Color fg,
    Color border, {
    required bool mono,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: bg,
      shape: BoxShape.circle,
      border: Border.all(color: border, width: 2),
    ),
    child: Text(
      text,
      style: mono
          ? AppTypography.mono(fg, fontSize: 9.5)
          : AppTypography.label(context.colors, fontSize: 10.5)
                .copyWith(color: fg, fontWeight: FontWeight.w700),
    ),
  );

  String _initials(String userId) {
    final name = CampusPresets.displayNameFor(userId);
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }
}
