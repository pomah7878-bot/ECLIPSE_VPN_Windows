import 'package:flutter/material.dart';

/// Единые токены дизайна ECLIPSE.
///
/// Те же значения продублированы в Android TV-приложении
/// (`ECLIPSE_Unlimited_TV/app/src/main/res/values/colors.xml` и `Theme.java`).
/// Меняя цвет здесь, меняйте и там.
abstract final class EclipseTokens {
  // Brand
  static const Color gold = Color(0xFFD8B45A);
  static const Color goldLight = Color(0xFFF3DC9A);
  static const Color goldDeep = Color(0xFF9E7B37);
  static const Color onGold = Color(0xFF05070D);

  // Shared accents (mirror Android TV colors.xml / DESIGN_SYSTEM.md)
  static const Color goldGlow = Color(0x66D8B45A);
  static const Color ember = Color(0xFFC79A45);
  static const Color bgGradientStart = Color(0xFF101521);

  // Dark surfaces
  static const Color bgDark = Color(0xFF05070D);
  static const Color surfaceDark = Color(0xFF0B111C);
  static const Color surfaceElevatedDark = Color(0xFF111827);
  static const Color borderDark = Color(0xFF252E40);
  static const Color textPrimaryDark = Color(0xFFF7F5EF);
  static const Color textSecondaryDark = Color(0xFFA9B3C5);
  static const Color textMutedDark = Color(0xFF6F7A8E);

  // Light surfaces
  static const Color bgLight = Color(0xFFF4F5F9);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceElevatedLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFDDE2EC);
  static const Color textPrimaryLight = Color(0xFF12151C);
  static const Color textSecondaryLight = Color(0xFF5C6474);
  static const Color textMutedLight = Color(0xFF7A8291);

  // Semantics (shared)
  static const Color success = Color(0xFF2ED47A);
  static const Color danger = Color(0xFFE0705A);

  // Radii
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 20;
  static const double radiusXl = 24;
  static const double radiusPill = 28;

  // Spacing
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double space2xl = 24;
  static const double space3xl = 32;

  /// Единая типографическая шкала. TV-клиент умножает её на uiScale.
  static const double display = 34;
  static const double headline = 22;
  static const double title = 18;
  static const double body = 14;
  static const double caption = 11;
}
