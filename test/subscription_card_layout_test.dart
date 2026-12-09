import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eclipse_vpn_windows/core/api/auth_api.dart';
import 'package:eclipse_vpn_windows/core/api/keys_api.dart';
import 'package:eclipse_vpn_windows/core/theme/app_theme.dart';
import 'package:eclipse_vpn_windows/features/profile/domain/subscription_summary.dart';
import 'package:eclipse_vpn_windows/features/profile/presentation/widgets/subscription_card.dart';

/// Карточка подписки не должна переполнять узкое окно и обязана
/// собираться в обеих темах — это ловит регрессии раскладки.
void main() {
  final now = DateTime(2026, 11, 4, 12);

  AccountSessionResponse session(List<AccountKeyDto> keys) => AccountSessionResponse(
        ok: true,
        loggedIn: true,
        canLinkOauth: false,
        keys: keys,
      );

  AccountKeyDto key(DateTime? expires, {int used = 0, int limit = 0}) => AccountKeyDto(
        keyId: 1,
        displayName: 'Все устройства',
        expiresAt: expires,
        trafficUsed: used,
        trafficLimit: limit,
        isActive: true,
      );

  Widget harness(SubscriptionSummary summary, {required bool dark, required double width}) {
    AppTheme.apply(dark);
    return MaterialApp(
      theme: AppTheme.currentTheme,
      home: Scaffold(
        backgroundColor: AppTheme.eclipseBlack,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            width: width,
            child: SubscriptionCard(
              summary: summary,
              onRenew: () {},
              onKeys: () {},
              onDevices: () {},
            ),
          ),
        ),
      ),
    );
  }

  const gb = 1024 * 1024 * 1024;

  testWidgets('активная подписка, тёмная тема, узкое окно', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final summary = SubscriptionSummary.build(
      session: session([
        key(DateTime(2026, 11, 16, 12), used: (5.5 * gb).round(), limit: 100 * gb),
      ]),
      devices: KeyDevicesResponse(currentCount: 2, maxDevices: 3, devices: const []),
      now: now,
    );
    await tester.pumpWidget(harness(summary, dark: true, width: 320));
    expect(tester.takeException(), isNull);
    expect(find.text('АКТИВНА'), findsOneWidget);
    expect(find.text('12 дней'), findsOneWidget);
    expect(find.text('5,5 из 100 ГБ'), findsOneWidget);
    expect(find.text('2 из 3'), findsOneWidget);
    expect(find.text('Продлить'), findsOneWidget);
  });

  testWidgets('истёкшая подписка, светлая тема', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final summary = SubscriptionSummary.build(
      session: session([key(DateTime(2026, 10, 20, 12))]),
      now: now,
    );
    await tester.pumpWidget(harness(summary, dark: false, width: 420));
    expect(tester.takeException(), isNull);
    expect(find.text('ИСТЕКЛА'), findsOneWidget);
    expect(find.text('Срок истёк'), findsOneWidget);
  });

  testWidgets('без подписки — кнопка покупки', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final summary = SubscriptionSummary.build(session: session([]), now: now);
    await tester.pumpWidget(harness(summary, dark: true, width: 420));
    expect(tester.takeException(), isNull);
    expect(find.text('БЕЗ ПОДПИСКИ'), findsOneWidget);
    expect(find.text('Оформить подписку'), findsOneWidget);
  });
}
