import 'package:flutter_test/flutter_test.dart';

import 'package:eclipse_vpn_windows/core/api/auth_api.dart';
import 'package:eclipse_vpn_windows/core/api/keys_api.dart';
import 'package:eclipse_vpn_windows/features/profile/domain/subscription_summary.dart';

void main() {
  final now = DateTime(2026, 11, 4, 12);

  AccountSessionResponse session(List<AccountKeyDto> keys) => AccountSessionResponse(
        ok: true,
        loggedIn: true,
        canLinkOauth: false,
        keys: keys,
      );

  AccountKeyDto key({
    int id = 1,
    String display = 'Ключ #1',
    DateTime? expires,
    int used = 0,
    int limit = 0,
    bool active = true,
    String? tariff,
    bool premium = false,
    bool admin = false,
    bool trial = false,
  }) =>
      AccountKeyDto(
        keyId: id,
        displayName: display,
        expiresAt: expires,
        trafficUsed: used,
        trafficLimit: limit,
        isActive: active,
        tariffName: tariff,
        isPremium: premium,
        isAdminGranted: admin,
        isTrial: trial,
      );

  const gb = 1024 * 1024 * 1024;

  test('пустой список ключей — «Нет подписки» с покупкой', () {
    final s = SubscriptionSummary.build(session: session([]), now: now);
    expect(s.level, SubscriptionLevel.none);
    expect(s.bigText, 'Нет подписки');
    expect(s.ctaText, 'Оформить подписку');
    expect(s.trafficText, isNull);
  });

  test('текущий ключ — самый долгий живой, а не первый истёкший', () {
    final keys = [
      key(id: 1, expires: DateTime(2026, 1, 1), active: false),
      key(id: 2, expires: DateTime(2026, 11, 16, 12)),
      key(id: 3, expires: DateTime(2027, 1, 1, 12)),
    ];
    expect(SubscriptionSummary.currentKey(keys, now)!.keyId, 3);
  });

  test('когда живых ключей нет — показываем первый', () {
    final keys = [
      key(id: 1, expires: DateTime(2026, 1, 1), active: false),
      key(id: 2, expires: DateTime(2026, 2, 1), active: false),
    ];
    expect(SubscriptionSummary.currentKey(keys, now)!.keyId, 1);
  });

  test('активная подписка: дни, дата, трафик, устройства', () {
    final s = SubscriptionSummary.build(
      session: session([
        key(
          expires: DateTime(2026, 11, 16, 12),
          used: (5.5 * gb).round(),
          limit: 100 * gb,
          tariff: 'Все устройства',
          premium: true,
        ),
      ]),
      devices: KeyDevicesResponse(currentCount: 2, maxDevices: 3, devices: const []),
      now: now,
    );
    expect(s.level, SubscriptionLevel.active);
    expect(s.statusLabel, 'Активна');
    expect(s.tariff, 'Все устройства');
    expect(s.planBadge, 'Premium');
    expect(s.bigText, '12 дней');
    expect(s.subText, 'до 16.11.2026');
    expect(s.trafficText, '5,5 из 100 ГБ');
    expect(s.trafficPercent, closeTo(5.5, 0.05));
    expect(s.devicesText, '2 из 3');
    expect(s.warningText, isNull);
    expect(s.ctaText, 'Продлить');
  });

  test('последняя неделя предупреждает о продлении', () {
    final s = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 11, 7, 12))]),
      now: now,
    );
    expect(s.level, SubscriptionLevel.expiring);
    expect(s.statusLabel, 'Истекает');
    expect(s.bigText, '3 дня');
    expect(s.warningText, contains('Продлите'));
  });

  test('меньше суток не превращается в «0 дней»', () {
    final s = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 11, 4, 20))]),
      now: now,
    );
    expect(s.bigText, 'Меньше суток');
  });

  test('истёкшая подписка просит продлить', () {
    final s = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 10, 20, 12))]),
      now: now,
    );
    expect(s.level, SubscriptionLevel.expired);
    expect(s.bigText, 'Срок истёк');
    expect(s.subText, 'был до 20.10.2026');
    expect(s.warningText, contains('Продлите'));
  });

  test('безлимит без процентной полосы', () {
    final s = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 12, 4, 12), used: 3 * gb)]),
      now: now,
    );
    expect(s.trafficText, '3,0 ГБ · Безлимит');
    expect(s.trafficPercent, isNull);
  });

  test('бейджи: админ выдал / пробный', () {
    final admin = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 12, 4, 12), admin: true)]),
      now: now,
    );
    expect(admin.planBadge, 'Выдана администратором');
    final trial = SubscriptionSummary.build(
      session: session([key(expires: DateTime(2026, 12, 4, 12), trial: true)]),
      now: now,
    );
    expect(trial.planBadge, 'Пробный');
  });

  test('русские склонения дней', () {
    expect(SubscriptionSummary.daysWord(1), 'день');
    expect(SubscriptionSummary.daysWord(2), 'дня');
    expect(SubscriptionSummary.daysWord(5), 'дней');
    expect(SubscriptionSummary.daysWord(11), 'дней');
    expect(SubscriptionSummary.daysWord(21), 'день');
  });

  test('гигабайты с запятой', () {
    expect(SubscriptionSummary.formatGb(0), '0');
    expect(SubscriptionSummary.formatGb(gb ~/ 2), '0,50');
    expect(SubscriptionSummary.formatGb((5.5 * gb).round()), '5,5');
    expect(SubscriptionSummary.formatGb(100 * gb), '100');
  });
}
