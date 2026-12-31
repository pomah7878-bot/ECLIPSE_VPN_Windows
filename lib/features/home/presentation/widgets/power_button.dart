import 'dart:math' show cos, pi, sin;

import 'package:flutter/material.dart';

import '../../../../core/motion/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

/// Центральная кнопка подключения: благородное золотое кольцо, тёмная
/// объёмная сфера, тонкая пунктирная орбита и мягкое свечение.
///
/// Все состояния (отключено / подключение / подключено / ошибка)
/// интерполируются плавно; hover усиливает свечение, нажатие слегка
/// сжимает кнопку. [ambientController] задаёт медленное вращение орбиты.
class PowerButton extends StatefulWidget {
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback onTap;
  final AnimationController pulseController;
  final AnimationController? ambientController;
  final Duration uptime;
  final double size;
  final String? label;

  const PowerButton({
    super.key,
    required this.isConnected,
    this.isConnecting = false,
    required this.onTap,
    required this.pulseController,
    this.ambientController,
    this.uptime = Duration.zero,
    this.size = 300,
    this.label,
  });

  @override
  State<PowerButton> createState() => _PowerButtonState();
}

class _PowerButtonState extends State<PowerButton> {
  bool _hovered = false;

  String get _uptimeText {
    final h = widget.uptime.inHours.toString().padLeft(2, '0');
    final m = (widget.uptime.inMinutes % 60).toString().padLeft(2, '0');
    final s = (widget.uptime.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String get _derivedLabel {
    if (widget.label != null) return widget.label!;
    if (widget.isConnecting) {
      return widget.isConnected ? 'ОТКЛЮЧЕНИЕ' : 'ПОДКЛЮЧЕНИЕ';
    }
    return widget.isConnected ? 'ПОДКЛЮЧЕНО' : 'ПОДКЛЮЧИТЬ';
  }

  @override
  Widget build(BuildContext context) {
    final activationTarget =
        widget.isConnected ? 1.0 : (widget.isConnecting ? 0.55 : 0.0);
    final statusKey = widget.isConnecting
        ? 'connecting'
        : (widget.isConnected ? 'on' : 'off');
    final size = widget.size;
    final iconSize = size * 0.18;
    final labelStyle = TextStyle(
      fontSize: size < 250 ? 13.5 : (size < 280 ? 15 : 16),
      fontWeight: FontWeight.w800,
      letterSpacing: 1.5,
      height: 1.1,
      color: widget.isConnected || widget.isConnecting
          ? AppTheme.goldAccent
          : AppTheme.textPrimary,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: EclipseMotion.standard,
          switchInCurve: EclipseMotion.entrance,
          switchOutCurve: EclipseMotion.exit,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.74, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: widget.isConnecting
              ? SizedBox(
                  key: const ValueKey('connecting'),
                  width: iconSize,
                  height: iconSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    color: AppTheme.goldAccent,
                    backgroundColor:
                        AppTheme.goldAccent.withValues(alpha: 0.14),
                  ),
                )
              : widget.isConnected
                  ? Stack(
                      key: const ValueKey('connected'),
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          color: EclipseTokens.success,
                          size: iconSize,
                        ),
                        Icon(
                          Icons.check_rounded,
                          color: AppTheme.onGold,
                          size: iconSize * 0.52,
                        ),
                      ],
                    )
                  : Icon(
                      Icons.power_settings_new_rounded,
                      key: const ValueKey('disconnected'),
                      color: AppTheme.goldAccent,
                      size: iconSize,
                    ),
        ),
        SizedBox(height: size * 0.032),
        SizedBox(
          width: size * 0.54,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedSwitcher(
              duration: EclipseMotion.fast,
              switchInCurve: EclipseMotion.gentle,
              switchOutCurve: EclipseMotion.exit,
              child: Text(
                _derivedLabel,
                key: ValueKey('$statusKey-$_derivedLabel'),
                style: labelStyle,
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: EclipseMotion.standard,
          curve: EclipseMotion.standardCurve,
          alignment: Alignment.topCenter,
          child: widget.isConnected
              ? Padding(
                  padding: EdgeInsets.only(top: size * 0.02),
                  child: Text(
                    _uptimeText,
                    style: TextStyle(
                      fontSize: size < 250 ? 11.5 : 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.0,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );

    return RepaintBoundary(
      child: EclipsePressable(
        onTap: widget.isConnecting ? null : widget.onTap,
        hoverScale: 1.018,
        pressedScale: 0.965,
        onHoverChanged: (value) {
          if (mounted) setState(() => _hovered = value);
        },
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: activationTarget),
            duration: EclipseMotion.emphasized,
            curve: EclipseMotion.standardCurve,
            builder: (context, activation, _) {
              return TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: _hovered ? 1 : 0),
                duration: EclipseMotion.standard,
                curve: EclipseMotion.standardCurve,
                builder: (context, hover, _) {
                  return AnimatedBuilder(
                    animation: Listenable.merge([
                      widget.pulseController,
                      if (widget.ambientController != null)
                        widget.ambientController!,
                    ]),
                    child: Center(child: content),
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _PowerButtonPainter(
                          activation: activation,
                          hover: hover,
                          pulseValue: widget.pulseController.isAnimating
                              ? widget.pulseController.value
                              : 0,
                          ambient: widget.ambientController?.value ?? 0,
                        ),
                        child: child,
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PowerButtonPainter extends CustomPainter {
  final double activation;
  final double hover;
  final double pulseValue;
  final double ambient;

  const _PowerButtonPainter({
    required this.activation,
    required this.hover,
    required this.pulseValue,
    required this.ambient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.36;
    final active = activation > 0.05;

    // 1. Мягкое объёмное свечение.
    final glowAlpha = (0.16 +
            activation * 0.18 +
            hover * 0.11 -
            (active ? pulseValue * 0.045 * activation : 0))
        .clamp(0.0, 1.0);
    final glowRadius =
        baseRadius + size.width * 0.15 + hover * size.width * 0.018;
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            EclipseTokens.goldLight.withValues(alpha: glowAlpha),
            EclipseTokens.gold.withValues(alpha: glowAlpha * 0.38),
            Colors.transparent,
          ],
          stops: const [0.36, 0.72, 1.0],
        ).createShader(
          Rect.fromCircle(center: center, radius: glowRadius),
        ),
    );

    // 2. Тонкая вращающаяся орбита из точек.
    final orbitRadius = baseRadius + size.width * 0.092;
    const dotCount = 72;
    final orbitRotation = ambient * 2 * pi;
    for (var i = 0; i < dotCount; i++) {
      final angle = orbitRotation + (i / dotCount) * 2 * pi;
      final dotCenter = Offset(
        center.dx + orbitRadius * cos(angle),
        center.dy + orbitRadius * sin(angle),
      );
      final major = i % 6 == 0;
      canvas.drawCircle(
        dotCenter,
        major ? size.width * 0.0068 : size.width * 0.0042,
        Paint()
          ..color = EclipseTokens.goldLight.withValues(
            alpha: (major ? 0.45 : 0.26) + activation * 0.16 + hover * 0.1,
          ),
      );
    }

    // 3. Технологические дуги вокруг кольца.
    final arcRadius = baseRadius + size.width * 0.052;
    final arcRect = Rect.fromCircle(center: center, radius: arcRadius);
    canvas.drawCircle(
      center,
      arcRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color =
            EclipseTokens.goldLight.withValues(alpha: 0.14 + hover * 0.08),
    );
    for (final entry in const [
      (-0.30, 0.42, 0.52),
      (0.80, 0.30, 0.26),
      (1.55, 0.22, 0.18),
    ]) {
      canvas.drawArc(
        arcRect,
        entry.$1 * pi + ambient * 2 * pi,
        entry.$2 * pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = entry.$3 > 0.4 ? 1.6 : 1.2
          ..color = EclipseTokens.goldLight.withValues(alpha: entry.$3),
      );
    }

    // 4. Тёмная объёмная сфера.
    final sphereRect = Rect.fromCircle(center: center, radius: baseRadius);
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.36, -0.44),
          radius: 1.06,
          colors: [
            Color(0xFF222C3F),
            Color(0xFF0D1420),
            Color(0xFF03060B),
          ],
          stops: [0.0, 0.52, 1.0],
        ).createShader(sphereRect),
    );

    // Тонкий блик по верхней внутренней кромке.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: baseRadius - 1.4),
      -pi * 0.82,
      pi * 0.55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.12 + hover * 0.05),
    );

    // 5. Основное золотое кольцо.
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = EclipseTokens.gold
            .withValues(alpha: 0.10 + activation * 0.13 + hover * 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3 + activation * 0.9 + hover * 0.35
        ..shader = SweepGradient(
          startAngle: -pi * 0.95,
          endAngle: pi * 1.25,
          colors: const [
            EclipseTokens.goldLight,
            EclipseTokens.gold,
            EclipseTokens.goldDeep,
            EclipseTokens.gold,
            EclipseTokens.goldLight,
          ],
          transform: GradientRotation(-pi * 0.35 + ambient * 2 * pi * 0.25),
        ).createShader(sphereRect),
    );

    // Яркая корона сверху-слева.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: baseRadius),
      -pi * 0.86,
      pi * 0.52,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.8 + activation * 0.5
        ..color = EclipseTokens.goldLight
            .withValues(alpha: (0.62 + hover * 0.25).clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
  }

  @override
  bool shouldRepaint(covariant _PowerButtonPainter oldDelegate) {
    return oldDelegate.activation != activation ||
        oldDelegate.hover != hover ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.ambient != ambient;
  }
}
