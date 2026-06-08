// lib/theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const bg       = Color(0xFF0A0C10);
  static const surface  = Color(0xFF111318);
  static const surface2 = Color(0xFF181B22);
  static const border   = Color(0xFF1F2330);
  static const border2  = Color(0xFF2A2F3E);
  static const text     = Color(0xFFE8ECF4);
  static const muted    = Color(0xFF5A6178);
  static const green    = Color(0xFF00D4AA);
  static const blue     = Color(0xFF0099FF);
  static const orange   = Color(0xFFFF8C42);
  static const red      = Color(0xFFFF4466);
  static const purple   = Color(0xFF8888FF);
  static const emergency= Color(0xFFFF2255);

  static Color eventColor(String event) => switch (event) {
    'DOSE_TAKEN'    => green,
    'DOSE_MISSED'   => red,
    'DOSE_SKIPPED'  => orange,
    'EMERGENCY'     => emergency,
    'DOSE_SNOOZED'  => purple,
    'DEVICE_ONLINE' => blue,
    _               => muted,
  };
}

class AppTheme {
  static ThemeData get dark => ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.green,
      secondary: AppColors.blue,
      surface: AppColors.surface,
      error: AppColors.red,
    ),
    textTheme: GoogleFonts.spaceGroteskTextTheme().apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.syne(
        color: AppColors.text,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
      shape: const Border(
        bottom: BorderSide(color: AppColors.border, width: 1),
      ),
    ),
    cardTheme: CardTheme(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.border2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppColors.muted),
      hintStyle: const TextStyle(color: AppColors.muted),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.black,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: GoogleFonts.syne(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1),
    useMaterial3: true,
  );
}
