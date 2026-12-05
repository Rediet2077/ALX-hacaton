import 'package:flutter/material.dart';

/// Colours taken from the design: lavender page, cream cards, deep purple actions.
class Palette {
  static const lavender = Color(0xFFEFEAF8);
  static const cream = Color(0xFFFAF8F4);
  static const purple = Color(0xFF4B2E83);
  static const ink = Color(0xFF1F1B24);
  static const muted = Color(0xFF6A6575);
  static const line = Color(0xFFE6E0D6);
  static const terracotta = Color(0xFFD9806A);
  static const teal = Color(0xFF3E8E7E);
  static const amber = Color(0xFFFBEFD5);
  static const amberInk = Color(0xFF6B4A1E);
  static const mint = Color(0xFFE3F2EC);
  static const mintInk = Color(0xFF1F5E4F);
  static const lilac = Color(0xFFECE6F5);
  static const danger = Color(0xFF9A3B1E);
}

ThemeData buildTheme() {
  const radius = BorderRadius.all(Radius.circular(14));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.purple, primary: Palette.purple, surface: Palette.cream),
    scaffoldBackgroundColor: Palette.cream,
    // Noto Sans Ethiopic is bundled so Amharic and Tigrinya draw correctly on every phone.
    fontFamilyFallback: const ['NotoSansEthiopic'],
    textTheme: ThemeData.light().textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink, fontFamilyFallback: const ['NotoSansEthiopic']),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.purple,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.purple,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Palette.purple, width: 1.2),
        minimumSize: const Size.fromHeight(54),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.purple)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.line)),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.line)),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: Palette.purple, width: 1.6)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Palette.lilac,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11)),
    ),
    // Lift messages above the sticky action button so they never cover it.
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 92)),
  );
}
