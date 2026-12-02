import 'package:flutter/material.dart';

/// Единые токены дизайна ECLIPSE.
///
/// Те же значения продублированы в Android TV-приложении
/// (`ECLIPSE_Unlimited_TV/app/src/main/res/values/colors.xml` и `Theme.java`).
/// Меняя цвет здесь, меняйте и там.
abstract final class EclipseTokens {
  // Brand
  static const Color gold = Color(0xFFF5C04A);
  static const Color goldLight = Color(0xFFFFD36B);
  static const Color goldDeep = Color(0xFFB8802F);
  static const Color onGold = Color(0xFF05070D);

  // Shared accents (mirror Android TV colors.xml / DESIGN_SYSTEM.md)
  static const Color goldGlow = Color(0x66F5C04A);
  static const Color ember = Color(0xFFE8A33D);
  static const Color bgGradientStart = Color(0xFF101A2E);

  // Dark surfaces
  static const Color bgDark = Color(0xFF05070D);
  static const Color surfaceDark = Color(0xFF0A1020);
  static const Color surfaceElevatedDark = Color(0xFF0D1426);
  static const Color borderDark = Color(0xFF2A3245);
  static const Color textPrimaryDark = Color(0xFFF5F7FA);
  static const Color textSecondaryDark = Color(0xFFA8B2C4);
  static const Color textMutedDark = Color(0xFF707B91);

  // Light surfaces
  static const Color bgLight = Color(0xFFF4F5F9);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceElevatedLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFDDE2EC);
  static const Color textPrimaryLight = Color(0xFF12151C);
  static const Color textSecondaryLight = Color(0xFF5C6474);
  static const Color textMutedLight = Color(0xFF7A8291);

  // Semantics (shared)
  static const Color success = Color(0xFF22C55E);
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
