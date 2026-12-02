import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Тема ECLIPSE VPN. Палитра синхронизирована с Android TV-приложением
/// через [EclipseTokens]: один золотой, одни поверхности, одна шкала радиусов
/// и типографики.
///
/// Статические геттеры сохранены для совместимости с экранами, которые
/// читают AppTheme напрямую.
class AppTheme {
  AppTheme._();

  static bool _dark = true;
  static bool get isDark => _dark;

  /// Текст на золотых кнопках — одинаковый в обеих темах.
  static const Color onGold = EclipseTokens.onGold;

  static Color eclipseBlack = EclipseTokens.bgDark;
  static Color eclipseBlackLight = EclipseTokens.surfaceDark;
  static Color navBackground = EclipseTokens.surfaceDark;
  static Color cardDark = EclipseTokens.surfaceElevatedDark;
  static Color cardDarkSecondary = EclipseTokens.surfaceDark;
  static Color cardBorder = EclipseTokens.borderDark;

  static Color goldAccent = EclipseTokens.gold;
  static Color goldLight = EclipseTokens.goldDeep;
  static Color goldDark = EclipseTokens.goldDeep;

  static Color textPrimary = EclipseTokens.textPrimaryDark;
  static Color textSecondary = EclipseTokens.textSecondaryDark;
  static Color textMuted = EclipseTokens.textMutedDark;

  static Color successGreen = EclipseTokens.success;
  static Color errorRed = EclipseTokens.danger;

  static LinearGradient get goldGradient => LinearGradient(
        colors: [
          _dark ? EclipseTokens.goldLight : EclipseTokens.goldDeep,
          EclipseTokens.gold,
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      );

  /// Переключает палитру. Вызывается до построения дерева.
  static void apply(bool dark) {
    _dark = dark;
    if (dark) {
      eclipseBlack = EclipseTokens.bgDark;
      eclipseBlackLight = EclipseTokens.surfaceDark;
      navBackground = EclipseTokens.surfaceDark;
      cardDark = EclipseTokens.surfaceElevatedDark;
      cardDarkSecondary = EclipseTokens.surfaceDark;
      cardBorder = EclipseTokens.borderDark;
      goldAccent = EclipseTokens.gold;
      goldLight = EclipseTokens.goldDeep;
      goldDark = EclipseTokens.goldDeep;
      textPrimary = EclipseTokens.textPrimaryDark;
      textSecondary = EclipseTokens.textSecondaryDark;
      textMuted = EclipseTokens.textMutedDark;
      successGreen = EclipseTokens.success;
      errorRed = EclipseTokens.danger;
    } else {
      eclipseBlack = EclipseTokens.bgLight;
      eclipseBlackLight = EclipseTokens.surfaceLight;
      navBackground = EclipseTokens.surfaceLight;
      cardDark = EclipseTokens.surfaceElevatedLight;
      cardDarkSecondary = EclipseTokens.surfaceLight;
      cardBorder = EclipseTokens.borderLight;
      goldAccent = EclipseTokens.goldDeep;
      goldLight = EclipseTokens.goldDeep;
      goldDark = EclipseTokens.goldDeep;
      textPrimary = EclipseTokens.textPrimaryLight;
      textSecondary = EclipseTokens.textSecondaryLight;
      textMuted = EclipseTokens.textMutedLight;
      successGreen = const Color(0xFF15803D);
      errorRed = const Color(0xFFB91C1C);
    }
  }

  static ThemeData get currentTheme => _build();

  static TextTheme get _typeScale => TextTheme(
        displayLarge: TextStyle(
          fontSize: EclipseTokens.display,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
          color: textPrimary,
        ),
        headlineLarge: TextStyle(
          fontSize: EclipseTokens.headline,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: EclipseTokens.title,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: EclipseTokens.body + 2,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: EclipseTokens.body,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        labelSmall: TextStyle(
          fontSize: EclipseTokens.caption,
          fontWeight: FontWeight.w500,
          color: textSecondary,
          letterSpacing: 0.4,
        ),
      );

  static ThemeData _build() {
    final brightness = _dark ? Brightness.dark : Brightness.light;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: goldAccent,
      onPrimary: onGold,
      secondary: goldLight,
      onSecondary: onGold,
      error: errorRed,
      onError: onGold,
      surface: cardDark,
      onSurface: textPrimary,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: eclipseBlack,
      colorScheme: colorScheme,
      textTheme: _typeScale,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const _EclipseFadeTransition(),
        },
      ),
      cardTheme: CardThemeData(
        color: cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusXl),
          side: BorderSide(color: cardBorder),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: navBackground,
        selectedItemColor: goldAccent,
        unselectedItemColor: textMuted,
        type: BottomNavigationBarType.fixed,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: goldAccent,
          foregroundColor: onGold,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          overlayColor: goldAccent.withValues(alpha: 0.10),
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          overlayColor: goldAccent.withValues(alpha: 0.08),
          side: BorderSide(color: goldAccent, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusMd),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusMd),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusMd),
          borderSide: BorderSide(color: goldAccent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        hintStyle: TextStyle(color: textMuted, fontSize: 15),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: eclipseBlack,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: EclipseTokens.title,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      dividerTheme: DividerThemeData(color: cardBorder),
      dialogTheme: DialogThemeData(
        backgroundColor: cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusXl),
          side: BorderSide(color: goldAccent.withValues(alpha: 0.45)),
        ),
        titleTextStyle: TextStyle(
          fontSize: EclipseTokens.title,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontSize: EclipseTokens.body + 1,
          color: textSecondary,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardDarkSecondary,
        selectedColor: goldAccent,
        side: BorderSide(color: cardBorder),
        labelStyle: TextStyle(fontSize: EclipseTokens.body - 1, color: textPrimary),
        secondaryLabelStyle: const TextStyle(fontSize: EclipseTokens.body - 1, color: onGold),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusSm),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onGold : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? goldAccent : cardBorder,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        overlayColor: WidgetStateProperty.all(
          goldAccent.withValues(alpha: 0.08),
        ),
        splashRadius: 18,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: cardDarkSecondary,
        contentTextStyle: TextStyle(color: textPrimary, fontSize: EclipseTokens.body),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EclipseTokens.radiusMd),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return base;
  }
}

/// Плавный fade между экранами — как в Android TV (200 ms).
class _EclipseFadeTransition extends PageTransitionsBuilder {
  const _EclipseFadeTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}
