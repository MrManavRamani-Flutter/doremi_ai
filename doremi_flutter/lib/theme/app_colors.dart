import 'package:flutter/material.dart';

class AppColors {
  // Deep Cyber-Obsidian Theme (Ultra-rich, zero washed-out look)
  static const Color background = Color(0xFF050811);
  static const Color surface = Color(0xFF0B0F1C);
  static const Color surfaceLight = Color(0xFF131B2E);
  static const Color card = Color(0xFF162038);
  static const Color cardLight = Color(0xFF223050);

  // Borders & Glows
  static const Color border = Color(0xFF1E2D4A);
  static const Color borderGlow = Color(0xFFEC4899); // Gwen Anodite Magenta Glow
  static const Color borderCyan = Color(0xFF06B6D4); // Quantum Electric Cyan Glow
  static const Color borderEmerald = Color(0xFF10B981); // Tennyson Emerald Glow

  // Gwen Tennyson Signature Vibrant Accents
  static const Color gwenPink = Color(0xFFEC4899);     // Anodite Mana Pink
  static const Color gwenRose = Color(0xFFF43F5E);     // Crimson Ruby Sweater
  static const Color gwenEmerald = Color(0xFF10B981);  // Vivid Emerald Eyes
  static const Color gwenCyan = Color(0xFF06B6D4);     // Quantum Aura Cyan
  static const Color gwenViolet = Color(0xFF8B5CF6);   // Celestial Cosmic Purple
  static const Color gwenAmber = Color(0xFFF59E0B);    // Warm Copper Hair Highlight
  static const Color primary = Color(0xFF3B82F6);      // Neon Blue
  static const Color secondary = Color(0xFF8B5CF6);    // Cyber Purple
  static const Color emerald = Color(0xFF10B981);      // Ready / Online Green
  static const Color rose = Color(0xFFEF4444);         // Mic / Recording Red
  static const Color amber = Color(0xFFF59E0B);        // Thinking Amber
  static const Color pink = Color(0xFFEC4899);         // Anime Pink

  // Text
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // 1000x High-End Gradients
  static const LinearGradient gwenManaGradient = LinearGradient(
    colors: [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF06B6D4)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient gwenAuraGradient = LinearGradient(
    colors: [Color(0xFFF43F5E), Color(0xFFEC4899)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emeraldGradient = LinearGradient(
    colors: [Color(0xFF10B981), Color(0xFF059669)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF3B82F6), Color(0xFF6366F1)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient listeningGradient = LinearGradient(
    colors: [Color(0xFFF43F5E), Color(0xFFEC4899), Color(0xFFDC2626)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient glassCardGradient = LinearGradient(
    colors: [Color(0xCC111827), Color(0x990F172A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
