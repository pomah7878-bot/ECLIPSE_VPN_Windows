import 'package:flutter/material.dart';

import '../../../core/motion/app_motion.dart';
import '../../../core/services/import_service.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/login_screen.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../import/presentation/import_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../../support/presentation/support_screen.dart';

/// Оболочка с нижней навигацией как в Android-приложении:
/// Главная / Тариф / Устройства / Поддержка.
/// Вкладка «Главная» показывает вход, пока нет сессии.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  int _direction = 1;

  static const _destinations = <_NavDestination>[
    _NavDestination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Главная',
    ),
    _NavDestination(
      icon: Icons.credit_card_outlined,
      activeIcon: Icons.credit_card_rounded,
      label: 'Тариф',
    ),
    _NavDestination(
      icon: Icons.desktop_windows_outlined,
      activeIcon: Icons.desktop_windows_rounded,
      label: 'Устройства',
    ),
    _NavDestination(
      icon: Icons.headphones_outlined,
      activeIcon: Icons.headphones_rounded,
      label: 'Поддержка',
    ),
  ];

  void _goTab(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _direction = index > _selectedIndex ? 1 : -1;
      _selectedIndex = index;
    });
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
  }

  void _openImport() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ImportScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedBuilder(
        animation: Listenable.merge([
          SessionService.loggedIn,
          ImportService().hasImport,
        ]),
        builder: (_, __) {
          final loggedIn = SessionService.loggedIn.value;
          final imported = ImportService().hasImport.value;
          final active = loggedIn || imported;
          final screens = <Widget>[
            active
                ? HomeScreen(
                    onOpenAccount: loggedIn ? _openProfile : _openImport,
                  )
                : LoginContent(onLoggedIn: () => _goTab(0)),
            const PurchaseScreen(),
            const DevicesScreen(),
            const SupportScreen(),
          ];
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < screens.length; i++)
                _AnimatedTabPage(
                  key: ValueKey('tab-$i'),
                  active: i == _selectedIndex,
                  direction: _direction,
                  child: screens[i],
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: _EclipseBottomNavBar(
        destinations: _destinations,
        selectedIndex: _selectedIndex,
        onSelected: _goTab,
      ),
    );
  }
}

/// Страница вкладки остаётся смонтированной (сохраняет состояние и прокрутку),
/// но плавно проявляется/растворяется и слегка сдвигается по направлению
/// перехода. Неактивные вкладки не получают ввод и не тикают анимациями.
class _AnimatedTabPage extends StatelessWidget {
  final bool active;
  final int direction;
  final Widget child;

  const _AnimatedTabPage({
    super.key,
    required this.active,
    required this.direction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: TickerMode(
          enabled: active,
          child: AnimatedOpacity(
            opacity: active ? 1 : 0,
            duration: EclipseMotion.standard,
            curve: active ? EclipseMotion.entrance : EclipseMotion.exit,
            child: AnimatedSlide(
              offset: active ? Offset.zero : Offset(0.045 * direction, 0),
              duration: EclipseMotion.standard,
              curve: EclipseMotion.standardCurve,
              child: AnimatedScale(
                scale: active ? 1 : 0.985,
                duration: EclipseMotion.standard,
                curve: EclipseMotion.standardCurve,
                child: RepaintBoundary(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavDestination {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Плавающий нижний док: стеклянная поверхность, золотая пилюля активного
/// раздела, плавная смена иконки и подписи.
class _EclipseBottomNavBar extends StatelessWidget {
  final List<_NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _EclipseBottomNavBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.navBackground.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppTheme.cardBorder),
          boxShadow: [
            BoxShadow(
              color:
                  Colors.black.withValues(alpha: AppTheme.isDark ? 0.38 : 0.12),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
    );
  }
}

class _EclipseNavItem extends StatelessWidget {
  final _NavDestination destination;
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.goldAccent.withValues(alpha: 0.13)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? AppTheme.goldAccent.withValues(alpha: 0.26)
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
                size: 24,
                color: active ? AppTheme.goldAccent : AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: EclipseMotion.standard,
              curve: EclipseMotion.standardCurve,
              style: TextStyle(
                fontSize: 11,
                height: 1.1,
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
          ],
        ),
      ),
    );
  }
}
