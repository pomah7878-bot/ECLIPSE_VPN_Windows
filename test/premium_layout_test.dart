import 'package:eclipse_vpn_windows/core/api/account_api.dart';
import 'package:eclipse_vpn_windows/core/api/auth_api.dart';
import 'package:eclipse_vpn_windows/core/api/keys_api.dart';
import 'package:eclipse_vpn_windows/core/services/vpn_service.dart';
import 'package:eclipse_vpn_windows/core/theme/app_theme.dart';
import 'package:eclipse_vpn_windows/core/widgets/eclipse_backdrop.dart';
import 'package:eclipse_vpn_windows/features/home/presentation/home_screen.dart';
import 'package:eclipse_vpn_windows/features/profile/presentation/profile_screen.dart';
import 'package:eclipse_vpn_windows/features/shell/presentation/widgets/eclipse_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _navDestinations = <EclipseNavDestination>[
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

Future<void> _pumpHome(
  WidgetTester tester,
  Size size,
  VpnStatus status,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppTheme.apply(true);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.currentTheme,
      home: Stack(
        children: [
          const Positioned.fill(child: EclipseBackdrop()),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: HomeScreen(
              key: ValueKey('${size.width}-${status.state}'),
              onOpenAccount: () {},
              onOpenSettings: () {},
              initialStatus: status,
            ),
            bottomNavigationBar: const EclipseBottomNavBar(
              destinations: _navDestinations,
              selectedIndex: 0,
              onSelected: _noop,
            ),
          ),
        ],
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

void _noop(int _) {}

void main() {
  testWidgets('Главная: все состояния без переполнений на разных размерах', (
    tester,
  ) async {
    final scenarios = <({VpnStatus status, String expected})>[
      (
        status: const VpnStatus(state: VpnState.disconnected),
        expected: 'VPN отключён',
      ),
      (
        status: const VpnStatus(
          state: VpnState.connecting,
          message: 'Получение сервера...',
        ),
        expected: 'Подключение...',
      ),
      (
        status: const VpnStatus(
          state: VpnState.connected,
          server: 'Германия · Reality',
          downloadMbps: 86.4,
          uploadMbps: 24.0,
          pingMs: 42,
          uptime: Duration(hours: 1, minutes: 23, seconds: 45),
        ),
        expected: 'VPN подключён',
      ),
      (
        status: const VpnStatus(
          state: VpnState.disconnecting,
          message: 'Отключение...',
        ),
        expected: 'Отключение...',
      ),
      (
        status: const VpnStatus(
          state: VpnState.error,
          message: 'Нужны права администратора.',
        ),
        expected: 'Ошибка соединения',
      ),
    ];

    for (final size in const [
      Size(420, 720),
      Size(520, 860),
      Size(1000, 900)
    ]) {
      for (final scenario in scenarios) {
        await _pumpHome(tester, size, scenario.status);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Переполнение главной: ${scenario.status.state} при $size',
        );
        expect(find.text(scenario.expected), findsWidgets);
        if (scenario.status.state == VpnState.connected) {
          expect(find.text('СЕССИЯ'), findsOneWidget);
          expect(find.text('01:23:45'), findsWidgets);
        }
      }
    }
  });

  testWidgets('Профиль: макет без переполнений на узком и широком окне', (
    tester,
  ) async {
    final now = DateTime.now();
    final session = AccountSessionResponse(
      ok: true,
      loggedIn: true,
      accountType: 'telegram',
      canLinkOauth: false,
      balanceHuman: '1 250 ₽',
      balanceCents: 125000,
      phone: '+7 999 123-45-67',
      email: 'user@example.com',
      keys: [
        AccountKeyDto(
          keyId: 22,
          displayName: 'ECLIPSE Unlimited',
          expiresAt: now.add(const Duration(days: 24)),
          trafficUsed: 42 * 1024 * 1024 * 1024,
          trafficLimit: 100 * 1024 * 1024 * 1024,
          isActive: true,
          serverName: 'Германия · Reality',
          tariffName: 'ECLIPSE Unlimited',
          isPremium: true,
        ),
      ],
    );
    final referral = ReferralInfo(
      enabled: true,
      referralLink: 'https://t.me/eclipse_vpn_bot?start=ref_12345',
      referralsCount: 3,
      balanceHuman: '300 ₽',
      balanceCents: 30000,
    );
    final history = HistoryInfo(
      balanceCents: 125000,
      items: [
        HistoryItem(
          at: '2026-12-28 14:20',
          cents: -39900,
          title: 'Продление ECLIPSE Unlimited',
        ),
      ],
    );
    final devices = KeyDevicesResponse(
      currentCount: 2,
      maxDevices: 5,
      devices: const [],
    );

    for (final size in const [Size(420, 720), Size(1000, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AppTheme.apply(true);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.currentTheme,
          home: Stack(
            children: [
              const Positioned.fill(child: EclipseBackdrop()),
              Scaffold(
                backgroundColor: Colors.transparent,
                body: ProfileScreen(
                  initialSession: session,
                  initialReferral: referral,
                  initialHistory: history,
                  initialDevices: devices,
                ),
              ),
            ],
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        tester.takeException(),
        isNull,
        reason: 'Переполнение профиля при $size',
      );
      expect(find.text('Профиль'), findsOneWidget);
      expect(find.text('Баланс: 1 250 ₽'), findsOneWidget);
    }
  });

  testWidgets('Главная: кнопки профиля, настроек и маршрутизации работают', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppTheme.apply(true);

    var accountTaps = 0;
    var settingsTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.currentTheme,
        home: Scaffold(
          body: HomeScreen(
            onOpenAccount: () => accountTaps++,
            onOpenSettings: () => settingsTaps++,
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tester.tap(find.byTooltip('Профиль'));
    await tester.pump();
    expect(accountTaps, 1);

    await tester.tap(find.byTooltip('Настройки'));
    await tester.pump();
    expect(settingsTaps, 1);

    await tester.tap(find.text('Маршрутизация'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Режимы маршрутизации'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.arrow_back_ios));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('VPN отключён'), findsWidgets);
  });
}
