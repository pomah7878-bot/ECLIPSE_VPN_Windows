import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

/// Космический горизонт главного экрана: планета за кнопкой питания,
/// золотая кромка, орбиты и звёзды. Рисуется один раз статичным painter'ом.
class HomeCosmicBackdrop extends StatelessWidget {
  final double powerTop;
  final double powerSize;

  const HomeCosmicBackdrop({
    super.key,
    required this.powerTop,
    required this.powerSize,
  });

  @override
  Widget build(BuildContext context) {
    if (!AppTheme.isDark) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _HomeCosmicPainter(
          powerTop: powerTop,
          powerSize: powerSize,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _HomeCosmicPainter extends CustomPainter {
  final double powerTop;
  final double powerSize;

  const _HomeCosmicPainter({
    required this.powerTop,
    required this.powerSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = powerTop + powerSize * 0.52;
    final powerCenter = Offset(cx, cy);

    // Мягкое золотое сияние за кнопкой питания.
    final haloRadius = powerSize * 0.86;
    canvas.drawCircle(
      powerCenter,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            EclipseTokens.gold.withValues(alpha: 0.17),
            EclipseTokens.gold.withValues(alpha: 0.06),
            Colors.transparent,
          ],
          stops: const [0.30, 0.62, 1.0],
        ).createShader(
          Rect.fromCircle(center: powerCenter, radius: haloRadius),
        ),
    );

    // Далёкие звёзды в верхней части экрана.
    final random = math.Random(424242);
    final starPaint = Paint();
    for (var i = 0; i < 90; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * (cy + powerSize * 0.35);
      final radius = 0.35 + random.nextDouble() * 0.9;
      final warm = random.nextDouble() > 0.75;
      starPaint.color = (warm ? EclipseTokens.goldLight : Colors.white)
          .withValues(alpha: 0.10 + random.nextDouble() * 0.30);
      canvas.drawCircle(Offset(x, y), radius, starPaint);
    }

    // Орбиты вокруг кнопки.
    for (final entry in const [
      (0.62, 0.16, -math.pi * 0.92, math.pi * 0.56),
      (0.70, 0.10, -math.pi * 0.10, math.pi * 0.42),
      (0.48, 0.09, math.pi * 0.15, math.pi * 0.35),
    ]) {
      final orbitRadius = powerSize * entry.$1;
      canvas.drawArc(
        Rect.fromCircle(center: powerCenter, radius: orbitRadius),
        entry.$3,
        entry.$4,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = EclipseTokens.goldLight.withValues(alpha: entry.$2),
      );
    }

    // Горизонт планеты.
    final horizonTop = powerTop + powerSize * 0.76;
    final planetRadius = math.max(size.width * 1.52, 620.0);
    final planetCenter = Offset(cx, horizonTop + planetRadius);
    final planetRect =
        Rect.fromCircle(center: planetCenter, radius: planetRadius);

    // Золотое свечение над кромкой.
    canvas.drawCircle(
      planetCenter,
      planetRadius + 10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30
        ..color = EclipseTokens.gold.withValues(alpha: 0.13)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );

    // Тёмная поверхность планеты.
    canvas.drawCircle(
      planetCenter,
      planetRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF111B2E),
            Color(0xFF070C16),
            Color(0xFF03050A),
          ],
          stops: [0.0, 0.32, 1.0],
        ).createShader(planetRect),
    );

    // Тонкие технологические широты на поверхности.
    canvas.save();
    canvas.clipPath(Path()..addOval(planetRect));
    for (final scale in const [0.985, 0.955, 0.915]) {
      canvas.drawCircle(
        planetCenter,
        planetRadius * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = EclipseTokens.gold.withValues(alpha: 0.07),
      );
    }
    canvas.restore();

    // Золотая кромка горизонта.
    canvas.drawCircle(
      planetCenter,
      planetRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = SweepGradient(
          startAngle: -math.pi * 0.92,
          endAngle: -math.pi * 0.08,
          colors: [
            EclipseTokens.gold.withValues(alpha: 0.05),
            EclipseTokens.goldLight.withValues(alpha: 0.72),
            EclipseTokens.gold.withValues(alpha: 0.88),
            EclipseTokens.goldLight.withValues(alpha: 0.62),
            EclipseTokens.gold.withValues(alpha: 0.05),
          ],
          stops: const [0.0, 0.26, 0.5, 0.74, 1.0],
        ).createShader(planetRect),
    );

    // Световая линия горизонта.
    canvas.drawLine(
      Offset(0, horizonTop + 1.5),
      Offset(size.width, horizonTop + 1.5),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            EclipseTokens.goldLight.withValues(alpha: 0.26),
            EclipseTokens.gold.withValues(alpha: 0.42),
            EclipseTokens.goldLight.withValues(alpha: 0.26),
            Colors.transparent,
          ],
          stops: const [0.0, 0.24, 0.5, 0.76, 1.0],
        ).createShader(Rect.fromLTWH(0, horizonTop, size.width, 3))
        ..strokeWidth = 2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  @override
  bool shouldRepaint(covariant _HomeCosmicPainter oldDelegate) =>
      oldDelegate.powerTop != powerTop || oldDelegate.powerSize != powerSize;
}
