import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_tokens.dart';

/// Общие декорации поверхностей — то же правило, что и в Android TV
/// (`MainActivity.round()`): тонкий вертикальный шин 1.10 → 1.0 → 0.85.
abstract final class EclipseDecoration {
  const EclipseDecoration._();

  /// Подсветка/затемнение RGB с сохранением альфы.
  static Color shade(Color color, double factor) {
    int lift(double channel) => (channel * factor).clamp(0, 255).round();
    return Color.fromARGB(
      (color.a * 255).round(),
      lift(color.r),
      lift(color.g),
      lift(color.b),
    );
  }

  /// Панель, карточка или пилюля: объём вместо плоской заливки.
  static BoxDecoration surface({
    Color? color,
    Color? border,
    double radius = EclipseTokens.radiusXl,
  }) {
    final base = color ?? AppTheme.cardDark;
    final line = border ?? AppTheme.cardBorder;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [shade(base, 1.10), base, shade(base, 0.85)],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: line),
      boxShadow: [
        BoxShadow(
          color: AppTheme.isDark ? const Color(0x66000000) : const Color(0x1212151C),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  /// Золотой градиент кнопок: светлый золотой → ember, как на TV.
  static LinearGradient get gold => const LinearGradient(
        colors: [EclipseTokens.goldLight, EclipseTokens.ember],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
}
