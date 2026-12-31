import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/eclipse_decoration.dart';

/// Карточка статистики соединения: аккуратная иконка, крупное значение
/// с единицей измерения и sparkline по реальной истории измерений.
///
/// Если история ещё не набрана, рисуется нейтральная базовая линия —
/// никаких выдуманных значений. Значение плавно интерполируется при
/// обновлении реальных данных.
class StatsCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final double? value;
  final int decimals;
  final String unit;
  final List<double> history;
  final bool active;

  const StatsCard({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.value,
    this.decimals = 1,
    required this.unit,
    this.history = const [],
    this.active = false,
  });

  String _format(double value) {
    if (decimals == 0) return value.round().toString();
    return value.toStringAsFixed(decimals);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: EclipseDecoration.surface(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.22),
                  ),
                ),
                child: Icon(icon, size: 13, color: accent),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.45,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: value ?? 0),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (context, animated, _) {
                  return Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: value == null ? '--' : _format(animated),
                          style: TextStyle(
                            fontSize: 25,
                            height: 1.05,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: active
                                ? AppTheme.textPrimary
                                : AppTheme.textSecondary,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        TextSpan(
                          text: ' $unit',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 22,
            width: double.infinity,
            child: CustomPaint(
              painter: _SparklinePainter(
                values: history,
                color: accent,
                active: active,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final bool active;

  const _SparklinePainter({
    required this.values,
    required this.color,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;

    if (values.length < 2) {
      final baseline = Paint()
        ..color = color.withValues(alpha: active ? 0.24 : 0.14)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(0, midY), Offset(size.width, midY), baseline);
      if (values.isNotEmpty) {
        final dotX = size.width * 0.72;
        canvas.drawCircle(
          Offset(dotX, midY),
          2.0,
          Paint()..color = color.withValues(alpha: 0.65),
        );
      }
      return;
    }

    final slice =
        values.length > 24 ? values.sublist(values.length - 24) : values;
    var minValue = slice.reduce((a, b) => a < b ? a : b);
    var maxValue = slice.reduce((a, b) => a > b ? a : b);
    if ((maxValue - minValue).abs() < 0.001) {
      maxValue = minValue + 1;
    }
    const padY = 4.0;
    final stepX = size.width / (slice.length - 1);
    Offset pointAt(int index) {
      final norm = (slice[index] - minValue) / (maxValue - minValue);
      return Offset(
        index * stepX,
        padY + (1 - norm) * (size.height - padY * 2),
      );
    }

    final path = Path();
    final first = pointAt(0);
    path.moveTo(first.dx, first.dy);
    for (var i = 1; i < slice.length; i++) {
      final prev = pointAt(i - 1);
      final current = pointAt(i);
      if (i == 1) {
        path.lineTo(current.dx, current.dy);
      } else {
        final mid = Offset(
          (prev.dx + current.dx) / 2,
          (prev.dy + current.dy) / 2,
        );
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
        if (i == slice.length - 1) {
          path.lineTo(current.dx, current.dy);
        }
      }
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: active ? 0.24 : 0.13),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: active ? 0.95 : 0.58),
    );
    final last = pointAt(slice.length - 1);
    canvas.drawCircle(
      last,
      2.2,
      Paint()..color = color.withValues(alpha: active ? 1 : 0.6),
    );
    if (active) {
      canvas.drawCircle(
        last,
        5.0,
        Paint()..color = color.withValues(alpha: 0.20),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.active != active ||
        oldDelegate.color != color ||
        oldDelegate.values.length != values.length ||
        (values.isNotEmpty &&
            oldDelegate.values.isNotEmpty &&
            oldDelegate.values.last != values.last);
  }
}
