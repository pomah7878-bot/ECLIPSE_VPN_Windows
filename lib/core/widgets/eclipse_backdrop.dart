import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';

/// Космический фон с виньеткой: край затемнён сильнее центра.
/// Аналог scrim-градиента в Android TV, но в виде Flutter-виджета.
class EclipseBackdrop extends StatelessWidget {
  const EclipseBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark;
    return AnimatedContainer(
      duration: EclipseMotion.emphasized,
      curve: EclipseMotion.standardCurve,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [
                  EclipseTokens.bgGradientStart,
                  EclipseTokens.bgDark,
                  EclipseTokens.bgDark,
                ]
              : [EclipseTokens.bgLight, EclipseTokens.surfaceLight],
        ),
      ),
      child: AnimatedContainer(
        duration: EclipseMotion.emphasized,
        curve: EclipseMotion.standardCurve,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: dark
                ? [Colors.transparent, const Color(0x6605070D)]
                : [Colors.transparent, const Color(0x0A12151C)],
          ),
        ),
      ),
    );
  }
}
