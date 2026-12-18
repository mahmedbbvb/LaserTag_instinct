import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF06070B);
  static const Color surface = Color(0xFF11141C);
  static const Color surfaceHigh = Color(0xFF1B202B);
  static const Color line = Color(0xFF2A3040);
  static const Color accent = Color(0xFFFF2E63);
  static const Color accentAlt = Color(0xFF29E0FF);
  static const Color good = Color(0xFF3DDC84);
  static const Color warn = Color(0xFFFFB020);
  static const Color danger = Color(0xFFFF4D4D);
  static const Color textDim = Color(0xFF8A93A6);
}

/// Player colours, in the same order the host assigns them. The target chips
/// on the game screen use the same colours as the lobby cards.
const List<Color> kPlayerColors = <Color>[
  Color(0xFF3DDC84),
  Color(0xFFFFB020),
  Color(0xFF29E0FF),
  Color(0xFFE6EAF2),
];

ThemeData buildTheme() {
  final ThemeData base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.accent,
      onPrimary: Colors.white,
      secondary: AppColors.accentAlt,
      surface: AppColors.surface,
      onSurface: Colors.white,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(56),
        side: const BorderSide(color: AppColors.line, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      hintStyle: const TextStyle(color: AppColors.textDim),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}

/// Small monospace style used by every debug readout.
const TextStyle kMono = TextStyle(
  fontFamily: 'monospace',
  fontSize: 11,
  height: 1.35,
  color: AppColors.textDim,
);
