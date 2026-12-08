import 'package:flutter/material.dart';
import 'theme_manager.dart';

class AppTheme {
  static ThemeData buildTheme(AppThemePreset preset, {String fontFamily = 'System'}) {
    final effectiveFont = fontFamily == 'System' ? null : fontFamily;
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: effectiveFont,
      scaffoldBackgroundColor: preset.background,
      colorScheme: ColorScheme.dark(
        primary: preset.primary,
        secondary: preset.secondary,
        surface: preset.surface,
        error: Colors.redAccent,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: preset.surface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: effectiveFont,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: preset.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: preset.secondary.withValues(alpha: 0.14)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: preset.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: preset.surface,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        actionTextColor: preset.secondary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: preset.background,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
    );
  }

  static ThemeData darkTheme() => buildTheme(ThemeManager.presets.first);
}
