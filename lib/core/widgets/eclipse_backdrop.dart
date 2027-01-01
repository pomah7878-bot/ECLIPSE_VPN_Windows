import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_tokens.dart';

/// Космический фон приложения: глубокий графит, деликатная звёздная
/// текстура, мягкие радиальные золотистые свечения и виньетка.
///
/// Рисуется один раз (без постоянных перерисовок), плавно меняет палитру
/// при переключении темы.
class EclipseBackdrop extends StatelessWidget {
  const EclipseBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    // Зависимость от Theme важна: каждая страница теперь рисует собственный
    // фон, и при смене темы он должен перестроиться вместе с ней.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedContainer(
            duration: EclipseMotion.emphasized,
            curve: EclipseMotion.standardCurve,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const [
                        Color(0xFF0D1320),
                        Color(0xFF070B13),
                        EclipseTokens.bgDark,
                      ]
                    : const [EclipseTokens.bgLight, EclipseTokens.surfaceLight],
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _StarfieldPainter(dark: dark),
              willChange: false,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.85, -0.95),
                  radius: 1.15,
                  colors: dark
                      ? [
                          EclipseTokens.gold.withValues(alpha: 0.10),
                          EclipseTokens.gold.withValues(alpha: 0.025),
                          Colors.transparent,
                        ]
                      : [
                          EclipseTokens.gold.withValues(alpha: 0.06),
                          Colors.transparent,
                        ],
                  stops: dark ? const [0.0, 0.45, 1.0] : const [0.0, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.95, 0.8),
                  radius: 1.05,
                  colors: dark
                      ? const [
                          Color(0x123E5A9A),
                          Color(0x060B111C),
                          Colors.transparent,
                        ]
                      : [
                          const Color(0x0A2B4C8C),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.95,
                  colors: dark
                      ? const [Colors.transparent, Color(0x8C03050A)]
                      : const [Colors.transparent, Color(0x0A12151C)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Детерминированное звёздное поле: лёгкое, без мерцания и лишних кадров.
class _StarfieldPainter extends CustomPainter {
  final bool dark;

  const _StarfieldPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(20261231);
    final count = (size.width * size.height / 5200).clamp(40, 160).round();
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius = 0.35 + random.nextDouble() * 0.95;
      final warm = random.nextDouble() > 0.72;
      final alpha =
          (dark ? 0.16 : 0.04) + random.nextDouble() * (dark ? 0.30 : 0.05);
      paint.color = (warm ? EclipseTokens.goldLight : Colors.white)
          .withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
