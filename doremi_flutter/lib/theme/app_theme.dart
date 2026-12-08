import 'package:flutter/material.dart';
import 'theme_manager.dart';

class AppTheme {
  static ThemeData buildTheme(
    AppThemePreset preset, {
    String fontFamily = 'System',
    double cardRadius = 14.0,
  }) {
    final effectiveFont = fontFamily == 'System' ? null : fontFamily;
    final inputRadius = (cardRadius - 2).clamp(4.0, 22.0);
    final dialogRadius = (cardRadius + 4).clamp(6.0, 28.0);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(inputRadius),
    );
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
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: preset.secondary.withValues(alpha: 0.14)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: preset.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(dialogRadius)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: buttonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: buttonShape),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(inputRadius),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: preset.surface,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        actionTextColor: preset.secondary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(inputRadius)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: preset.background,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(inputRadius)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
    );
  }

  static ThemeData darkTheme() => buildTheme(ThemeManager.presets.first);
}
