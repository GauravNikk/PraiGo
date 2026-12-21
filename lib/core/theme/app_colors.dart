import 'package:flutter/material.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgSurfaceAlt,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentPrimary,
    required this.accentVolt,
    required this.accentVoltInk,
    required this.statusOpen,
    required this.statusLow,
    required this.statusFull,
    required this.statusError,
  });

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgSurfaceAlt;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentPrimary;
  final Color accentVolt;
  final Color accentVoltInk;
  final Color statusOpen;
  final Color statusLow;
  final Color statusFull;
  final Color statusError;

  static const light = AppColors(
    bgCanvas: Color(0xFFF7F6F2),
    bgSurface: Color(0xFFFFFFFF),
    bgSurfaceAlt: Color(0xFFEFECE6),
    borderSubtle: Color(0xFFE4E0D8),
    textPrimary: Color(0xFF111318),
    textSecondary: Color(0xFF5C616E),
    accentPrimary: Color(0xFFFF5733),
    accentVolt: Color(0xFFD7F94D),
    accentVoltInk: Color(0xFF111318),
    statusOpen: Color(0xFF16A34A),
    statusLow: Color(0xFFD97706),
    statusFull: Color(0xFF6B7280),
    statusError: Color(0xFFDC2626),
  );

  static const dark = AppColors(
    bgCanvas: Color(0xFF0D0E12),
    bgSurface: Color(0xFF16181F),
    bgSurfaceAlt: Color(0xFF1F222C),
    borderSubtle: Color(0xFF2A2E3B),
    textPrimary: Color(0xFFF5F6FA),
    textSecondary: Color(0xFF9CA3B4),
    accentPrimary: Color(0xFFFF6B4A),
    accentVolt: Color(0xFFD7F94D),
    accentVoltInk: Color(0xFF111318),
    statusOpen: Color(0xFF22C55E),
    statusLow: Color(0xFFF59E0B),
    statusFull: Color(0xFF6B7280),
    statusError: Color(0xFFF87171),
  );

  @override
  AppColors copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgSurfaceAlt,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? accentPrimary,
    Color? accentVolt,
    Color? accentVoltInk,
    Color? statusOpen,
    Color? statusLow,
    Color? statusFull,
    Color? statusError,
  }) => AppColors(
    bgCanvas: bgCanvas ?? this.bgCanvas,
    bgSurface: bgSurface ?? this.bgSurface,
    bgSurfaceAlt: bgSurfaceAlt ?? this.bgSurfaceAlt,
    borderSubtle: borderSubtle ?? this.borderSubtle,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    accentPrimary: accentPrimary ?? this.accentPrimary,
    accentVolt: accentVolt ?? this.accentVolt,
    accentVoltInk: accentVoltInk ?? this.accentVoltInk,
    statusOpen: statusOpen ?? this.statusOpen,
    statusLow: statusLow ?? this.statusLow,
    statusFull: statusFull ?? this.statusFull,
    statusError: statusError ?? this.statusError,
  );

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t)!,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t)!,
      bgSurfaceAlt: Color.lerp(bgSurfaceAlt, other.bgSurfaceAlt, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentVolt: Color.lerp(accentVolt, other.accentVolt, t)!,
      accentVoltInk: Color.lerp(accentVoltInk, other.accentVoltInk, t)!,
      statusOpen: Color.lerp(statusOpen, other.statusOpen, t)!,
      statusLow: Color.lerp(statusLow, other.statusLow, t)!,
      statusFull: Color.lerp(statusFull, other.statusFull, t)!,
      statusError: Color.lerp(statusError, other.statusError, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}
