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
/// но в каждый момент времени на экране только одна вкладка. Неактивные
/// страницы уходят в [Offstage] и не рисуются, поэтому старые экраны не могут
/// накладываться на новую вкладку. Новая страница плавно въезжает и проявляется
/// поверх общего фона; её анимация живёт снаружи [TickerMode], чтобы
/// переключение можно было прервать в любой момент.
class _AnimatedTabPage extends StatefulWidget {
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
  State<_AnimatedTabPage> createState() => _AnimatedTabPageState();
}

class _AnimatedTabPageState extends State<_AnimatedTabPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: EclipseMotion.standard,
    );
    // Первая вкладка должна появиться сразу, без пустого кадра на старте.
    if (widget.active) _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant _AnimatedTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      _controller.forward(from: 0);
    } else {
      // Уходящую вкладку не растворяем поверх следующей: она сразу уходит
      // в Offstage, а контроллер сбрасывается для повторного входа.
      _controller
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    return Offstage(
      offstage: !active,
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: TickerMode(
            enabled: active,
            child: AnimatedBuilder(
              animation: _controller,
              child: RepaintBoundary(child: widget.child),
              builder: (context, child) {
                final t = EclipseMotion.entrance.transform(_controller.value);
                return Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(
                      18 * widget.direction * (1 - t),
                      0,
                    ),
                    child: child,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
