import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Единый логотип-надпись для всех экранов Windows и Android TV.
///
/// ECLIPSE — основной цвет текста, Unlimited — фирменный золотой.
/// Никаких трёх разных написаний бренда.
class EclipseWordmark extends StatelessWidget {
  const EclipseWordmark({super.key, this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    final size = large ? EclipseTokens.headline : EclipseTokens.title;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          'ECLIPSE',
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            letterSpacing: large ? 2 : 1,
            color: AppTheme.textPrimary,
          ),
        ),
        SizedBox(width: large ? 8 : 6),
        Text(
          'Unlimited',
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w500,
            color: AppTheme.goldAccent,
          ),
        ),
      ],
    );
  }
}
