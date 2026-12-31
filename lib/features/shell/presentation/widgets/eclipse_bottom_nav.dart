import 'package:flutter/material.dart';

import '../../../../core/motion/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';

class EclipseNavDestination {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const EclipseNavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Плавающий нижний док в стиле PREMIUM DARK TECHNOLOGY: стеклянная
/// поверхность, золотая пилюля активного раздела, мягкое подчёркивание
/// и плавная смена иконки/подписи.
class EclipseBottomNavBar extends StatelessWidget {
  final List<EclipseNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const EclipseBottomNavBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xF2161E2D), Color(0xF20D1420)],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppTheme.goldAccent.withValues(alpha: 0.16),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: AppTheme.isDark ? 0.50 : 0.12,
                  ),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
                if (AppTheme.isDark)
                  BoxShadow(
                    color: EclipseTokens.gold.withValues(alpha: 0.06),
                    blurRadius: 26,
                    spreadRadius: -8,
                    offset: const Offset(0, -2),
                  ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              child: Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _EclipseNavItem(
                        destination: destinations[i],
                        active: i == selectedIndex,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EclipseNavItem extends StatelessWidget {
  final EclipseNavDestination destination;
  final bool active;
  final VoidCallback onTap;

  const _EclipseNavItem({
    required this.destination,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return EclipsePressable(
      onTap: onTap,
      hoverScale: 1.03,
      pressedScale: 0.955,
      child: AnimatedContainer(
        duration: EclipseMotion.standard,
        curve: EclipseMotion.standardCurve,
        padding: const EdgeInsets.fromLTRB(6, 7, 6, 6),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.goldAccent.withValues(alpha: 0.11)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: active
                ? AppTheme.goldAccent.withValues(alpha: 0.24)
                : Colors.transparent,
          ),
        ),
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
                  scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: Icon(
                active ? destination.activeIcon : destination.icon,
                key: ValueKey(active),
                size: 23,
                color: active ? AppTheme.goldAccent : AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: EclipseMotion.standard,
              curve: EclipseMotion.standardCurve,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.1,
                fontFamily: 'Segoe UI',
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: 0.2,
                color: active ? AppTheme.goldAccent : AppTheme.textMuted,
              ),
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: EclipseMotion.standard,
              curve: EclipseMotion.standardCurve,
              width: active ? 22 : 0,
              height: 2,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: const LinearGradient(
                  colors: [EclipseTokens.goldLight, EclipseTokens.gold],
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: EclipseTokens.gold.withValues(alpha: 0.55),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
