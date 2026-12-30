import 'package:flutter/material.dart';

/// Palette disamakan dengan portal web SI PARIK BANGKA.
/// Tidak ada lagi aksen hijau/teal lama pada aplikasi mobile.
class AppColors {
  static const ink = Color(0xFF102331);
  static const inkSoft = Color(0xFF536B7A);
  static const paper = Color(0xFFF6F9FC);
  static const paperBlue = Color(0xFFE2EFF6);
  static const portalNavy = Color(0xFF143248);
  static const portalNavy2 = Color(0xFF0C2233);
  static const portalAccent = Color(0xFF1D6E8A);
  static const portalAccentSoft = Color(0xFFE0F1F7);
  static const portalBg = Color(0xFFEDF2F7);
  static const portalBorder = Color(0xFFCFDBE4);
  static const sand = Color(0xFFE6C99B);
  static const danger = Color(0xFFC8283B);
  static const success = Color(0xFF15803D);
  static const warning = Color(0xFFD97706);

  // Palet aksen kontras untuk kartu & peran agar tampilan tidak flat.
  static const ocean = Color(0xFF0284C7);
  static const oceanSoft = Color(0xFFE0F2FE);
  static const coral = Color(0xFFEA580C);
  static const coralSoft = Color(0xFFFFEDD5);
  static const indigo = Color(0xFF4338CA);
  static const indigoSoft = Color(0xFFE0E7FF);
  static const emerald = Color(0xFF059669);
  static const emeraldSoft = Color(0xFFD1FAE5);
  static const amber = Color(0xFFD97706);
  static const amberSoft = Color(0xFFFEF3C7);
  static const plum = Color(0xFF7C3AED);
  static const plumSoft = Color(0xFFEDE9FE);
  static const rose = Color(0xFFE11D48);
  static const roseSoft = Color(0xFFFFE4E6);
  static const tealRich = Color(0xFF0D9488);
  static const tealRichSoft = Color(0xFFCCFBF1);

  // Alias untuk source lama.
  static const teal = portalAccent;
  static const tealDark = portalNavy;
  static const aqua = Color(0xFFA7D3E4);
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
      elevation: 1,
      shadowColor: Color(0x18102331),
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w800,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 8,
      shadowColor: const Color(0x26102331),
      indicatorColor: AppColors.oceanSoft,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: AppColors.portalNavy);
        }
        return const IconThemeData(color: AppColors.inkSoft);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.portalNavy,
          );
        }
        return const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.inkSoft,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: AppColors.inkSoft),
      hintStyle: const TextStyle(color: Color(0xFF7D92A0)),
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
        borderSide: const BorderSide(color: AppColors.ocean, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x22102331),
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFD5E1EB), width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.portalNavy,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        elevation: 2,
        shadowColor: const Color(0x33143248),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.portalNavy,
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.portalNavy,
      labelStyle: const TextStyle(
        color: AppColors.ink,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      secondaryLabelStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      side: const BorderSide(color: AppColors.portalBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.portalNavy,
      foregroundColor: Colors.white,
      elevation: 4,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.portalNavy,
    ),
  );
}
