import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:window_manager/window_manager.dart';

import 'core/api/api_client.dart';
import 'core/api/auth_api.dart';
import 'core/motion/app_motion.dart';
import 'core/services/app_lock_service.dart';
import 'core/services/ad_block_service.dart';
import 'core/services/auto_connect_service.dart';
import 'core/services/deeplink_service.dart';
import 'core/services/import_service.dart';
import 'core/services/kill_switch_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/oauth_providers_service.dart';
import 'core/services/onboarding_service.dart';
import 'core/services/session_service.dart';
import 'core/services/settings_service.dart';
import 'core/services/split_tunnel_service.dart';
import 'core/services/theme_service.dart';
import 'core/services/tray_service.dart';
import 'core/services/vpn_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/eclipse_backdrop.dart';
import 'features/lock/presentation/lock_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/shell/presentation/main_screen.dart';

Future<void> main(List<String> args) async {
  // Второй экземпляр, запущенный Windows по deep-link'у eclipsevpn://,
  // пересылает URL первому экземпляру и завершается.
  final deepLink = await DeepLinkService.handleLaunchArgs(args);
  if (deepLink != null &&
      await DeepLinkService.forwardToRunningInstance(deepLink)) {
    exit(0);
  }
  // Повторный запуск ярлыка: активируем уже работающее окно и выходим.
  if (deepLink == null &&
      await DeepLinkService.forwardToRunningInstance('eclipsevpn://activate')) {
    exit(0);
  }

  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();
  const windowOptions = WindowOptions(
    size: Size(520, 860),
    minimumSize: Size(420, 720),
    maximumSize: Size(1100, 1000),
    center: true,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.normal,
    title: 'ECLIPSE VPN',
  );
  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  // Инициализация сервисов до первого кадра
  await ApiClient().init();
  await OAuthProvidersService.instance.init();
  await SettingsService().init();
  await AdBlockService().init();
  await SplitTunnelService().init();
  await ThemeService().init();
  await AppLockService().init();
  await OnboardingService().init();
  await ImportService().init();
  await NotificationService().init();
  await KillSwitchService().recoverOnStartup();
  launchAtStartup.setup(
      appName: 'ECLIPSE VPN', appPath: Platform.resolvedExecutable);
  await DeepLinkService.instance.startReceiver();
  DeepLinkService.instance.imports.listen(requestExternalImport);
  await DeepLinkService.registerProtocolHandler();
  // Deep-link холодного старта: первый экземпляр не запущен — обрабатываем сами.
  if (deepLink != null) {
    DeepLinkService.instance.injectLaunchCode(deepLink);
    final imported = DeepLinkService.parseImport(deepLink);
    if (imported != null) requestExternalImport(imported);
  }

  // Тихая проверка сохранённой cookie-сессии
  bool isLoggedIn = false;
  try {
    final session = await AuthApi().getSession();
    isLoggedIn = session?.loggedIn ?? false;
    SessionService.avatarBase64.value =
        isLoggedIn ? session?.avatarBase64 : null;
  } catch (_) {
    isLoggedIn = false;
  }
  SessionService.setLoggedIn(isLoggedIn);

  runApp(const EclipseVPNApp());
}

/// Навигатор всего приложения: диалоги поверх текущего экрана.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Импорт подписки извне (deep-link или второй экземпляр) — только с
/// подтверждения пользователя: приёмник не должен молча менять VPN.
void requestExternalImport(String url) {
  if (!ImportService.looksSupported(url)) return;
  final ctx = appNavigatorKey.currentContext;
  if (ctx == null) {
    // UI ещё не поднялся — повторим после первого кадра.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = appNavigatorKey.currentContext;
      if (c != null) _showImportDialog(c, url);
    });
    return;
  }
  _showImportDialog(ctx, url);
}

void _showImportDialog(BuildContext ctx, String url) {
  final host = Uri.tryParse(url)?.host ?? url;
  showEclipseDialog<bool>(
    context: ctx,
    builder: (dctx) => AlertDialog(
      backgroundColor: AppTheme.cardDark,
      title: const Text('Импорт подписки'),
      content: Text(
          'Извне получена ссылка на подписку ($host).\n\nИмпортировать её в ECLIPSE VPN? Текущая подписка будет заменена.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('Отмена')),
        TextButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: const Text('Импортировать')),
      ],
    ),
  ).then((ok) {
    if (ok == true) ImportService().setUrl(url);
  });
}

class EclipseVPNApp extends StatefulWidget {
  const EclipseVPNApp({super.key});

  @override
  State<EclipseVPNApp> createState() => _EclipseVPNAppState();
}

class _EclipseVPNAppState extends State<EclipseVPNApp>
    with WindowListener, WidgetsBindingObserver {
  final _vpn = VpnService();
  final _tray = TrayService();
  StreamSubscription<VpnStatus>? _vpnNotifySub;
  VpnState? _lastNotifiedState;
  DateTime? _lastAvatarRefresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    windowManager.setPreventClose(true);
    _tray.onQuit = _quit;
    _tray.init();
    _vpnNotifySub = _vpn.statusStream.listen(_onVpnStatus);
    AutoConnectService().start();
  }

  void _onVpnStatus(VpnStatus status) {
    if (status.state == _lastNotifiedState) return;
    _lastNotifiedState = status.state;
    switch (status.state) {
      case VpnState.connected:
        NotificationService().show(
          'ECLIPSE VPN подключён',
          status.server.isEmpty ? 'Трафик защищён' : 'Сервер: ${status.server}',
        );
        unawaited(KillSwitchService().onConnected().catchError((Object e) {
          NotificationService()
              .show('Kill Switch', 'Не удалось включить защиту: $e');
        }));
        break;
      case VpnState.disconnected:
        NotificationService()
            .show('ECLIPSE VPN отключён', 'Трафик снова идёт напрямую');
        break;
      case VpnState.error:
        NotificationService().show(
          'Не удалось подключиться',
          status.message.isEmpty ? 'Проверьте соединение' : status.message,
        );
        break;
      default:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    windowManager.removeListener(this);
    AutoConnectService().stop();
    _vpnNotifySub?.cancel();
    _tray.dispose();
    _vpn.dispose();
    super.dispose();
  }

  /// Крестик окна — свернуть в трей, VPN продолжает работать.
  @override
  void onWindowClose() async {
    if (!await windowManager.isPreventClose()) return;
    await windowManager.hide();
  }

  @override
  void onWindowMinimize() {
    AppLockService().lock();
  }

  Future<void> _quit() async {
    await KillSwitchService().onExit();
    await _vpn.disconnect();
    await windowManager.destroy();
    exit(0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    final now = DateTime.now();
    if (_lastAvatarRefresh != null &&
        now.difference(_lastAvatarRefresh!).inMinutes < 1) {
      return;
    }
    _lastAvatarRefresh = now;
    unawaited(_refreshSession());
  }

  Future<void> _refreshSession() async {
    try {
      final session = await AuthApi().getSession();
      if (session == null) return;
      SessionService.setLoggedIn(session.loggedIn);
      SessionService.avatarBase64.value = session.avatarBase64;
    } catch (_) {
      // Офлайн или сервер недоступен: показываем предыдущий аватар.
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeService().isDark,
      builder: (_, dark, __) {
        AppTheme.apply(dark);
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'ECLIPSE VPN',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.currentTheme,
          themeAnimationDuration: EclipseMotion.emphasized,
          themeAnimationCurve: EclipseMotion.standardCurve,
          builder: (context, child) => Stack(
            children: [
              const Positioned.fill(child: EclipseBackdrop()),
              if (child != null) child,
            ],
          ),
          home: ValueListenableBuilder<bool>(
            valueListenable: OnboardingService().done,
            builder: (_, done, __) => AnimatedSwitcher(
              duration: EclipseMotion.standard,
              switchInCurve: EclipseMotion.entrance,
              switchOutCurve: EclipseMotion.exit,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.985, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: done
                  ? const _AppGate(key: ValueKey('app-gate'))
                  : OnboardingScreen(
                      key: const ValueKey('onboarding'),
                      onDone: () => OnboardingService().markDone(),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Показывает экран PIN-блокировки поверх приложения, если оно заперто.
class _AppGate extends StatelessWidget {
  const _AppGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppLockService().locked,
      builder: (_, locked, __) => AnimatedSwitcher(
        duration: EclipseMotion.standard,
        switchInCurve: EclipseMotion.entrance,
        switchOutCurve: EclipseMotion.exit,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.99, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: locked
            ? const LockScreen(key: ValueKey('lock'))
            : const MainScreen(key: ValueKey('main')),
      ),
    );
  }
}
