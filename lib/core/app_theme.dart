import 'package:flutter/material.dart';

/// Palette disamakan dengan portal web SI PARIK BANGKA.
/// Tidak ada lagi aksen hijau/teal lama pada aplikasi mobile.
class AppColors {
  static const ink = Color(0xFF142A39);
  static const inkSoft = Color(0xFF67808E);
  static const paper = Color(0xFFF7FAFB);
  static const paperBlue = Color(0xFFEAF3F5);
  static const portalNavy = Color(0xFF18364C);
  static const portalNavy2 = Color(0xFF102C40);
  static const portalAccent = Color(0xFF5E8B9D);
  static const portalAccentSoft = Color(0xFFEAF3F5);
  static const portalBg = Color(0xFFF4F7F8);
  static const portalBorder = Color(0xFFDDE6E9);
  static const sand = Color(0xFFE6C99B);
  static const danger = Color(0xFFB33A3A);
  static const success = Color(0xFF2B7A4B);
  static const warning = Color(0xFFC37B12);

  // Alias untuk source lama. Warnanya sekarang mengikuti biru portal web,
  // sehingga seluruh layar lama otomatis konsisten tanpa aksen teal hijau.
  static const teal = portalAccent;
  static const tealDark = portalNavy;
  static const aqua = Color(0xFFB9D1DA);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.portalNavy,
    brightness: Brightness.light,
    primary: AppColors.portalNavy,
    secondary: AppColors.portalAccent,
    surface: Colors.white,
    error: AppColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.portalBg,
    fontFamilyFallback: const ['Arial', 'sans-serif'],
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w800,
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.portalAccentSoft,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: AppColors.inkSoft),
      hintStyle: const TextStyle(color: Color(0xFF8A9BA4)),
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
        borderSide: const BorderSide(color: AppColors.portalAccent, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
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
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.portalNavy,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.portalNavy,
      foregroundColor: Colors.white,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.portalNavy,
    ),
  );
}
