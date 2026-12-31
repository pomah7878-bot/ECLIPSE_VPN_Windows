import 'dart:math' show cos, pi, sin;

import 'package:flutter/material.dart';

import '../../../../core/motion/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

/// Кнопка питания как в Android-приложении:
/// - отключено: тёмный круг, тонкое золотое кольцо, тонкие лучи,
///   золотая иконка питания и белая надпись «ПОДКЛЮЧИТЬ»
/// - подключено: яркое свечение, зелёный щит с галочкой,
///   золотая надпись «ПОДКЛЮЧЕНО» и белый таймер сессии
///
/// Свечение и насыщенность кольца плавно интерполируются между состояниями,
/// иконка/подпись меняются через fade+scale, а сама кнопка мягко реагирует
/// на наведение и нажатие.
class PowerButton extends StatelessWidget {
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback onTap;
  final AnimationController pulseController;
  final Duration uptime;
  final double size;

  const PowerButton({
    super.key,
    required this.isConnected,
    this.isConnecting = false,
    required this.onTap,
    required this.pulseController,
    this.uptime = Duration.zero,
    this.size = 300,
  });

  String get _uptimeText {
    final h = uptime.inHours.toString().padLeft(2, '0');
    final m = (uptime.inMinutes % 60).toString().padLeft(2, '0');
    final s = (uptime.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final activation = isConnected ? 1.0 : (isConnecting ? 0.55 : 0.0);
    final statusKey = isConnecting
        ? 'connecting'
        : (isConnected ? 'connected' : 'disconnected');
    final label = isConnecting
        ? 'ПОДКЛЮЧЕНИЕ...'
        : (isConnected ? 'ПОДКЛЮЧЕНО' : 'ПОДКЛЮЧИТЬ');

    return EclipsePressable(
      onTap: isConnecting ? null : onTap,
      hoverScale: 1.02,
      pressedScale: 0.97,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: activation),
          duration: EclipseMotion.emphasized,
          curve: EclipseMotion.standardCurve,
          builder: (context, animatedActivation, _) {
            return AnimatedBuilder(
              animation: pulseController,
              builder: (context, child) {
                return CustomPaint(
                  painter: _PowerButtonPainter(
                    activation: animatedActivation,
                    pulseValue:
                        pulseController.isAnimating ? pulseController.value : 0,
                  ),
                  child: child,
                );
              },
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: EclipseMotion.standard,
                      switchInCurve: EclipseMotion.entrance,
                      switchOutCurve: EclipseMotion.exit,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.7, end: 1)
                              .animate(animation),
                          child: child,
                        ),
                      ),
                      child: isConnecting
                          ? SizedBox(
                              key: const ValueKey('connecting'),
                              width: 52,
                              height: 52,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: AppTheme.goldAccent,
                              ),
                            )
                          : isConnected
                              ? const Stack(
                                  key: ValueKey('connected'),
                                  alignment: Alignment.center,
                                  children: [
                                    Icon(Icons.shield,
                                        color: EclipseTokens.success, size: 56),
                                    Icon(Icons.check,
                                        color: AppTheme.onGold, size: 30),
                                  ],
                                )
                              : Icon(
                                  Icons.power_settings_new,
                                  key: const ValueKey('disconnected'),
                                  color: AppTheme.goldAccent,
                                  size: 56,
                                ),
                    ),
                    const SizedBox(height: 10),
                    AnimatedSwitcher(
                      duration: EclipseMotion.fast,
                      switchInCurve: EclipseMotion.gentle,
                      switchOutCurve: EclipseMotion.exit,
                      child: Text(
                        label,
                        key: ValueKey(statusKey),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: isConnected || isConnecting
                              ? AppTheme.goldAccent
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: EclipseMotion.standard,
                      curve: EclipseMotion.standardCurve,
                      alignment: Alignment.topCenter,
                      child: isConnected
                          ? Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _uptimeText,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            )
                          : const SizedBox(width: double.infinity, height: 0),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PowerButtonPainter extends CustomPainter {
  final double activation;
  final double pulseValue;

  _PowerButtonPainter({
    required this.activation,
    required this.pulseValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width / 2 - 46;

    // 1. Мягкое внешнее свечение (плавно растёт с активацией).
    final glowAlpha =
        (0.16 + activation * 0.22 - pulseValue * 0.10 * activation)
            .clamp(0.0, 1.0);
    final glowRadius = baseRadius + 34 + activation * 10 * pulseValue;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.goldAccent.withValues(alpha: glowAlpha),
          AppTheme.goldAccent.withValues(alpha: glowAlpha * 0.4),
          Colors.transparent,
        ],
        stops: const [0.45, 0.75, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
    canvas.drawCircle(center, glowRadius, glowPaint);

    // 2. Тонкие лучи разной длины.
    const rayCount = 64;
    for (int i = 0; i < rayCount; i++) {
      final angle = (i / rayCount) * 2 * pi - pi / 2;
      final len = 8.0 + ((i * 7) % 13) + (activation * pulseValue * 4);
      final inner = Offset(
        center.dx + (baseRadius + 7) * cos(angle),
        center.dy + (baseRadius + 7) * sin(angle),
      );
      final outer = Offset(
        center.dx + (baseRadius + 7 + len) * cos(angle),
        center.dy + (baseRadius + 7 + len) * sin(angle),
      );
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color =
              AppTheme.goldAccent.withValues(alpha: 0.45 + activation * 0.3)
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Тёмный круг.
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()..color = EclipseTokens.bgDark,
    );

    // 4. Золотое кольцо.
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..color = AppTheme.goldAccent
            .withValues(alpha: (0.80 + activation * 0.15).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 + activation * 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _PowerButtonPainter oldDelegate) {
    return oldDelegate.activation != activation ||
        oldDelegate.pulseValue != pulseValue;
  }
}
