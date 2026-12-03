// theme.dart

import 'package:flutter/material.dart';

class AppTheme {
  // =========================================================
  // COLORS
  // =========================================================

  static const Color background = Color(0xFF050B18);

  static const Color surface = Color(0xFF0B1628);

  static const Color card = Color(0xFF101D33);

  static const Color primary = Color(0xFF3B82F6);

  static const Color secondary = Color(0xFF06B6D4);

  static const Color accent = Color(0xFF67E8F9);

  static const Color success = Color(0xFF4ADE80);

  static const Color warning = Color(0xFFFBBF24);

  static const Color danger = Color(0xFFEF4444);

  static const Color textPrimary = Colors.white;

  static const Color textSecondary = Color(0xFF94A3B8);

  static const Color border = Color.fromARGB(20, 255, 255, 255);

  // =========================================================
  // MAIN THEME
  // =========================================================

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,

    brightness: Brightness.dark,

    scaffoldBackgroundColor: background,

    fontFamily: "Poppins",

    colorScheme: const ColorScheme.dark(
      primary: primary,
      secondary: secondary,
      surface: surface,
    ),

    // =====================================================
    // APP BAR
    // =====================================================
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,

      titleTextStyle: TextStyle(
        color: textPrimary,
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),

      iconTheme: IconThemeData(color: textPrimary),
    ),

    // =====================================================
    // CARD THEME
    // =====================================================
    cardTheme: CardThemeData(
      color: card,

      elevation: 0,

      shadowColor: Colors.black.withValues(alpha: 0.4),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),

        side: const BorderSide(color: border),
      ),
    ),

    // =====================================================
    // NAVIGATION BAR
    // =====================================================
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,

      indicatorColor: accent.withValues(alpha: 0.18),

      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            color: textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          );
        }

        return const TextStyle(color: textSecondary, fontSize: 12);
      }),

      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: accent, size: 26);
        }

        return const IconThemeData(color: textSecondary, size: 24);
      }),
    ),

    // =====================================================
    // INPUT FIELDS
    // =====================================================
    inputDecorationTheme: InputDecorationTheme(
      filled: true,

      fillColor: Colors.white.withValues(alpha: 0.04),

      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),

      hintStyle: const TextStyle(color: textSecondary, fontSize: 14),

      labelStyle: const TextStyle(color: textSecondary),

      prefixIconColor: textSecondary,

      suffixIconColor: textSecondary,

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),

        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),

        borderSide: const BorderSide(color: accent, width: 1.4),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),

        borderSide: const BorderSide(color: danger),
      ),
    ),

    // =====================================================
    // ELEVATED BUTTON
    // =====================================================
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 0,

        backgroundColor: primary,

        foregroundColor: Colors.white,

        minimumSize: const Size(double.infinity, 58),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),

        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),

    // =====================================================
    // OUTLINED BUTTON
    // =====================================================
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,

        side: BorderSide(color: accent.withValues(alpha: 0.35)),

        minimumSize: const Size(double.infinity, 56),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),

        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),

    // =====================================================
    // TEXT BUTTON
    // =====================================================
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,

        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),

    // =====================================================
    // ICONS
    // =====================================================
    iconTheme: const IconThemeData(color: textPrimary, size: 24),

    // =====================================================
    // TEXT THEME
    // =====================================================
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: textPrimary,
        fontSize: 34,
        fontWeight: FontWeight.bold,
        letterSpacing: -1,
      ),

      headlineMedium: TextStyle(
        color: textPrimary,
        fontSize: 28,
        fontWeight: FontWeight.bold,
      ),

      titleLarge: TextStyle(
        color: textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),

      titleMedium: TextStyle(
        color: textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),

      bodyLarge: TextStyle(color: textPrimary, fontSize: 16, height: 1.6),

      bodyMedium: TextStyle(color: textSecondary, fontSize: 14, height: 1.5),

      bodySmall: TextStyle(color: textSecondary, fontSize: 12),
    ),

    // =====================================================
    // DIVIDER
    // =====================================================
    dividerTheme: DividerThemeData(
      color: Colors.white.withValues(alpha: 0.08),
      thickness: 1,
      space: 1,
    ),

    // =====================================================
    // SWITCH
    // =====================================================
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(accent),

      trackColor: WidgetStateProperty.all(accent.withValues(alpha: 0.3)),
    ),

    // =====================================================
    // PROGRESS INDICATOR
    // =====================================================
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: accent,
      linearTrackColor: card,
      circularTrackColor: card,
    ),

    // =====================================================
    // SNACKBAR
    // =====================================================
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surface,

      contentTextStyle: const TextStyle(color: textPrimary),

      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

      behavior: SnackBarBehavior.floating,
    ),
  );

  // =========================================================
  // COMMON DECORATIONS
  // =========================================================

  static BoxDecoration glassCard = BoxDecoration(
    borderRadius: BorderRadius.circular(24),

    color: Colors.white.withValues(alpha: 0.05),

    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),

    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.2),
        blurRadius: 20,
        offset: const Offset(0, 10),
      ),
    ],
  );

  // =========================================================
  // GRADIENTS
  // =========================================================

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],

    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkGradient = LinearGradient(
    colors: [Color(0xFF091428), Color(0xFF050B18)],

    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
