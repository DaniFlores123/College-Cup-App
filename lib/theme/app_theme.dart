import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colores de marca College Cup.
/// 👉 Cambia SOLO estos valores hexadecimales para ajustar toda la app.
class CCColors {
  static const primary = Color(0xFF0B2A5B); // Azul marino College Cup
  static const primaryDark = Color(0xFF061A3A);
  static const accent = Color(0xFFF5B301); // Dorado "copa"
  static const background = Color(0xFFF4F6FA);
  static const surface = Colors.white;
  static const text = Color(0xFF1B2333);
  static const muted = Color(0xFF6B7385);
  static const success = Color(0xFF1E9E5A);
  static const danger = Color(0xFFD64545);
  static const warning = Color(0xFFE08A00);
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: CCColors.primary,
      primary: CCColors.primary,
      secondary: CCColors.accent,
      surface: CCColors.surface,
      error: CCColors.danger,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: CCColors.text,
      displayColor: CCColors.text,
    );

    final radius = BorderRadius.circular(14);

    return base.copyWith(
      scaffoldBackgroundColor: CCColors.background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: CCColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: CCColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: radius),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: Colors.black.withValues(alpha: 0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: CCColors.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: CCColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: CCColors.primary,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          side: const BorderSide(color: CCColors.primary),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: CCColors.primaryDark,
        selectedIconTheme: IconThemeData(color: CCColors.primaryDark),
        unselectedIconTheme: IconThemeData(color: Colors.white70),
        selectedLabelTextStyle:
            TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        unselectedLabelTextStyle: TextStyle(color: Colors.white70),
        indicatorColor: CCColors.accent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: CCColors.accent.withValues(alpha: 0.35),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
