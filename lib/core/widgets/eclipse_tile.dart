import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_theme.dart';
import '../theme/eclipse_decoration.dart';

/// Премиальная иконка в мягком цветном бейдже — единый стиль для карточек
/// главного экрана и меню профиля.
class EclipseIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const EclipseIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.20),
            color.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// Универсальная премиальная плитка-кнопка: объёмная поверхность,
/// мягкий hover-подъём, анимированная рамка и pressed-отклик.
class EclipseTile extends StatefulWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool emphasized;

  const EclipseTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.radius = 20,
    this.emphasized = false,
  });

  @override
  State<EclipseTile> createState() => _EclipseTileState();
}

class _EclipseTileState extends State<EclipseTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = widget.emphasized || _hovered;
    return EclipsePressable(
      onTap: widget.onTap,
      onHoverChanged: (value) {
        if (mounted) setState(() => _hovered = value);
      },
      child: AnimatedContainer(
        duration: EclipseMotion.standard,
        curve: EclipseMotion.standardCurve,
        padding: widget.padding,
        decoration: EclipseDecoration.surface(
          radius: widget.radius,
          border: highlighted
              ? AppTheme.goldAccent.withValues(alpha: _hovered ? 0.40 : 0.30)
              : AppTheme.cardBorder,
        ),
        child: Row(
          children: [
            widget.leading,
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: 8),
              widget.trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
