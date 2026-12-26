import 'package:material_ui/material_ui.dart';

/// Brand palette. Semantic colours (success, warning, danger) are shared by
/// light and dark themes.
abstract final class AppColors {
  static const primary = Color(0xFF6C5CE7);
  static const primaryDark = Color(0xFF4B3FCB);
  static const accent = Color(0xFF00D4A0);
  static const success = Color(0xFF12B981);
  static const warning = Color(0xFFF5A524);
  static const danger = Color(0xFFEF5A6F);
  static const gold = Color(0xFFFFC857);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6C5CE7), Color(0xFF3B2FB5)],
  );

  static const accentGradient = LinearGradient(
    colors: [Color(0xFF00D4A0), Color(0xFF3DDC97)],
  );

  static const darkBackground = Color(0xFF0E0F1A);
  static const darkSurface = Color(0xFF181A2A);
  static const lightBackground = Color(0xFFF5F6FC);
}
