import 'dart:math' show cos, pi, sin;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Логотип затмения: тёмная сфера с тонким золотым кольцом, яркой
/// короной справа-сверху и мягким ореолом. [glow] (0..1) позволяет
/// деликатно пульсировать свечением в шапке.
class EclipseLogo extends StatelessWidget {
  final double size;
  final double glow;

  const EclipseLogo({super.key, this.size = 120, this.glow = 0});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _EclipseLogoPainter(glow: glow)),
    );
  }
}

class _EclipseLogoPainter extends CustomPainter {
  final double glow;

  const _EclipseLogoPainter({required this.glow});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final bodyRadius = r * 0.78;

    // Мягкий тёплый ореол.
    final halo = r * (1.06 + glow * 0.08);
    canvas.drawCircle(
      center,
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            EclipseTokens.goldLight.withValues(alpha: 0.16 + glow * 0.16),
            EclipseTokens.gold.withValues(alpha: 0.10 + glow * 0.07),
            Colors.transparent,
          ],
          stops: const [0.38, 0.68, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: halo)),
    );

    // Тёмная объёмная сфера.
    canvas.drawCircle(
      center,
      bodyRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.42),
          radius: 1.05,
          colors: [
            Color(0xFF1D2637),
            Color(0xFF0B111C),
            Color(0xFF03060C),
          ],
          stops: [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: bodyRadius)),
    );

    // Основное золотое кольцо.
    final ringRect = Rect.fromCircle(center: center, radius: bodyRadius);
    canvas.drawCircle(
      center,
      bodyRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.052
        ..shader = const SweepGradient(
          startAngle: -pi * 0.9,
          endAngle: pi * 1.35,
          colors: [
            EclipseTokens.goldLight,
            EclipseTokens.gold,
            EclipseTokens.goldDeep,
            EclipseTokens.gold,
            EclipseTokens.goldLight,
          ],
          transform: GradientRotation(-pi * 0.35),
        ).createShader(ringRect),
    );

    // Яркая корона сверху-справа.
    final corona = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.038
      ..color = EclipseTokens.goldLight.withValues(alpha: 0.88 + glow * 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: bodyRadius - size.width * 0.012),
      -pi * 0.78,
      pi * 0.62,
      false,
      corona,
    );

    // Тонкая внутренняя линия для глубины.
    canvas.drawCircle(
      center,
      bodyRadius - size.width * 0.055,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.05),
    );
  }

  @override
  bool shouldRepaint(covariant _EclipseLogoPainter oldDelegate) =>
      oldDelegate.glow != glow;
}

/// Маленький логотип для шапки главного экрана.
class EclipseLogoSmall extends StatelessWidget {
  final double glow;

  const EclipseLogoSmall({super.key, this.glow = 0});

  @override
  Widget build(BuildContext context) {
    return EclipseLogo(size: 40, glow: glow);
  }
}

/// Лучи вокруг кнопки питания (используется и в логотипе экрана входа).
double rayAngle(int index, int count) => (index / count) * 2 * pi - pi / 2;

Offset polar(Offset center, double radius, double angle) => Offset(
      center.dx + radius * cos(angle),
      center.dy + radius * sin(angle),
    );
