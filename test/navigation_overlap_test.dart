import 'package:eclipse_vpn_windows/core/services/session_service.dart';
import 'package:eclipse_vpn_windows/core/theme/app_theme.dart';
import 'package:eclipse_vpn_windows/features/shell/presentation/main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Регрессия: при переключении вкладок старая страница замораживалась
/// в AnimatedOpacity на opacity=1 из-за TickerMode снаружи анимации.
/// В результате под новой вкладкой оставались все ранее открытые экраны.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppTheme.apply(true);
    SessionService.setLoggedIn(true);
  });

  tearDown(() {
    SessionService.setLoggedIn(false);
  });

  Future<void> settle(WidgetTester tester, [int ms = 700]) async {
    await tester.pump();
    await tester.pump(Duration(milliseconds: ms));
  }

  testWidgets('нижнее меню показывает только выбранную вкладку', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.currentTheme,
        home: const MainScreen(),
      ),
    );
    await settle(tester, 1000);

    // На главной не должно быть одновременно видимого контента остальных вкладок.
    expect(find.text('Личный кабинет'), findsNothing);
    expect(find.text('Мои устройства'), findsNothing);
    expect(
      find.textContaining('Здравствуйте! Я AI-помощник'),
      findsNothing,
    );

    Future<void> go(String label) async {
      await tester.tap(find.text(label));
      await settle(tester);
    }

    await go('Тариф');
    expect(find.text('Личный кабинет'), findsOneWidget);
    expect(find.text('Мои устройства'), findsNothing);
    expect(find.textContaining('Здравствуйте! Я AI-помощник'), findsNothing);

    await go('Устройства');
    expect(find.text('Мои устройства'), findsOneWidget);
    expect(find.text('Личный кабинет'), findsNothing);

    await go('Поддержка');
    expect(
      find.textContaining('Здравствуйте! Я AI-помощник'),
      findsOneWidget,
    );
    expect(find.text('Мои устройства'), findsNothing);
    expect(find.text('Личный кабинет'), findsNothing);

    await go('Главная');
    expect(find.text('Личный кабинет'), findsNothing);
    expect(find.text('Мои устройства'), findsNothing);
    expect(find.textContaining('Здравствуйте! Я AI-помощник'), findsNothing);
  });

  testWidgets('быстрые переключения вкладок не накапливают старые экраны', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(520, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.currentTheme,
        home: const MainScreen(),
      ),
    );
    await settle(tester, 1000);

    for (final label in [
      'Тариф',
      'Устройства',
      'Поддержка',
      'Главная',
      'Поддержка'
    ]) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await settle(tester);

    expect(
      find.textContaining('Здравствуйте! Я AI-помощник'),
      findsOneWidget,
    );
    expect(find.text('Личный кабинет'), findsNothing);
    expect(find.text('Мои устройства'), findsNothing);
    expect(find.text('VPN отключён'), findsNothing);
  });
}
