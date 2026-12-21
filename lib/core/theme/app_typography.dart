import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static TextStyle display(AppColors c, {double fontSize = 28}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.15,
        color: c.textPrimary,
      );

  static TextStyle cardTitle(AppColors c, {double fontSize = 17}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.25,
        color: c.textPrimary,
      );

  static TextStyle body(AppColors c, {double fontSize = 14}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: c.textSecondary,
      );

  static TextStyle label(AppColors c, {double fontSize = 13}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: c.textPrimary,
      );

  static TextStyle mono(
    Color color, {
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
  }) => GoogleFonts.jetBrainsMono(
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: 1.2,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );
}
