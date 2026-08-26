import 'package:flutter/material.dart';

class AppColors {
  static const ink = Color(0xFF172B36);
  static const inkSoft = Color(0xFF6B7E87);
  static const paper = Color(0xFFF7FAF9);
  static const paperBlue = Color(0xFFEAF2F3);
  static const teal = Color(0xFF2F7180);
  static const tealDark = Color(0xFF2F7180);
  static const aqua = Color(0xFF5E8B9D);
  static const sand = Color(0xFFE6C99B);
  static const portalNavy = Color(0xFF183748);
  static const portalNavy2 = Color(0xFF102C39);
  static const portalBg = Color(0xFFF5F7F8);
  static const portalBorder = Color(0xFFE1E7E9);
  static const danger = Color(0xFFB33A3A);
  static const success = Color(0xFF2B7A4B);
  static const warning = Color(0xFFC37B12);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.tealDark,
    brightness: Brightness.light,
    primary: AppColors.portalNavy,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.portalBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.portalBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.portalBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.teal, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.portalBorder),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.portalNavy,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
  );
}
