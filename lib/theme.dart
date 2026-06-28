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

// ── Theme-aware chrome colors ─────────────────────────────────────────────────

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.border2,
    required this.text,
    required this.muted,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color border;
  final Color border2;
  final Color text;
  final Color muted;

  // Exact current AppColors chrome values
  static const dark = AppPalette(
    bg:       Color(0xFF0A0C10),
    surface:  Color(0xFF111318),
    surface2: Color(0xFF181B22),
    border:   Color(0xFF1F2330),
    border2:  Color(0xFF2A2F3E),
    text:     Color(0xFFE8ECF4),
    muted:    Color(0xFF5A6178),
  );

  // Off-white surfaces, dark text, same neon-green accent
  static const light = AppPalette(
    bg:       Color(0xFFF0F2F8),
    surface:  Color(0xFFFFFFFF),
    surface2: Color(0xFFF4F6FB),
    border:   Color(0xFFDDE1EC),
    border2:  Color(0xFFC8CEDF),
    text:     Color(0xFF0D1117),
    muted:    Color(0xFF6B748A),
  );

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? border,
    Color? border2,
    Color? text,
    Color? muted,
  }) =>
      AppPalette(
        bg:       bg       ?? this.bg,
        surface:  surface  ?? this.surface,
        surface2: surface2 ?? this.surface2,
        border:   border   ?? this.border,
        border2:  border2  ?? this.border2,
        text:     text     ?? this.text,
        muted:    muted    ?? this.muted,
      );

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      bg:       Color.lerp(bg,       other.bg,       t)!,
      surface:  Color.lerp(surface,  other.surface,  t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      border:   Color.lerp(border,   other.border,   t)!,
      border2:  Color.lerp(border2,  other.border2,  t)!,
      text:     Color.lerp(text,     other.text,     t)!,
      muted:    Color.lerp(muted,    other.muted,    t)!,
    );
  }
}

extension PaletteX on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

// ── Page transition: simple fade-through ──────────────────────────────────────
class _FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeIn),
        child: child,
      );
}

// ── Themes ────────────────────────────────────────────────────────────────────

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
    extensions: const [AppPalette.dark],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _FadePageTransitionsBuilder(),
        TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: _FadePageTransitionsBuilder(),
        TargetPlatform.linux:   _FadePageTransitionsBuilder(),
        TargetPlatform.macOS:   _FadePageTransitionsBuilder(),
      },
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
    cardTheme: CardThemeData(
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

  static ThemeData get light => ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppPalette.light.bg,
    colorScheme: ColorScheme.light(
      primary: AppColors.green,
      secondary: AppColors.blue,
      surface: AppPalette.light.surface,
      error: AppColors.red,
    ),
    extensions: const [AppPalette.light],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _FadePageTransitionsBuilder(),
        TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: _FadePageTransitionsBuilder(),
        TargetPlatform.linux:   _FadePageTransitionsBuilder(),
        TargetPlatform.macOS:   _FadePageTransitionsBuilder(),
      },
    ),
    textTheme: GoogleFonts.spaceGroteskTextTheme().apply(
      bodyColor: AppPalette.light.text,
      displayColor: AppPalette.light.text,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppPalette.light.surface,
      foregroundColor: AppPalette.light.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.syne(
        color: AppPalette.light.text,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
      shape: Border(
        bottom: BorderSide(color: AppPalette.light.border, width: 1),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppPalette.light.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppPalette.light.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppPalette.light.surface2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppPalette.light.border2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppPalette.light.border2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
      labelStyle: TextStyle(color: AppPalette.light.muted),
      hintStyle: TextStyle(color: AppPalette.light.muted),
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
    dividerTheme: DividerThemeData(
      color: AppPalette.light.border,
      thickness: 1,
    ),
    useMaterial3: true,
  );
}
