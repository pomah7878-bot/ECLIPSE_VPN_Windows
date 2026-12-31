import 'package:flutter/material.dart';

import '../../../core/motion/app_motion.dart';
import '../../../core/services/import_service.dart';
import '../../../core/services/session_service.dart';
import '../../auth/presentation/login_screen.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../import/presentation/import_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../support/presentation/support_screen.dart';
import 'widgets/eclipse_bottom_nav.dart';

/// Оболочка с нижней навигацией: Главная / Тариф / Устройства / Поддержка.
/// Вкладка «Главная» показывает вход, пока нет сессии.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  int _direction = 1;

  static const _destinations = <EclipseNavDestination>[
    EclipseNavDestination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Главная',
    ),
    EclipseNavDestination(
      icon: Icons.credit_card_outlined,
      activeIcon: Icons.credit_card_rounded,
      label: 'Тариф',
    ),
    EclipseNavDestination(
      icon: Icons.desktop_windows_outlined,
      activeIcon: Icons.desktop_windows_rounded,
      label: 'Устройства',
    ),
    EclipseNavDestination(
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

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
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
                    onOpenSettings: _openSettings,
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
      bottomNavigationBar: EclipseBottomNavBar(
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
