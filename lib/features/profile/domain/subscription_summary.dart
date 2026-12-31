import '../../../../core/api/auth_api.dart';
import '../../../../core/api/keys_api.dart';

/// Уровень подписки для акцентной карточки профиля.
enum SubscriptionLevel { none, active, expiring, expired }

/// Что карточка подписки в профиле говорит пользователю: статус, тариф,
/// остаток дней, трафик и устройства. Чистая логика без виджетов —
/// числа и формулировки покрыты юнит-тестами.
class SubscriptionSummary {
  /// Пилл статуса: «Активна», «Истекает», «Истекла», «Без подписки».
  final String statusLabel;
  final SubscriptionLevel level;

  /// Название тарифа.
  final String tariff;

  /// Второй бейдж: Premium / выдана администратором / пробный. null — нет.
  final String? planBadge;

  /// Крупная строка: «12 дней», «Меньше суток», «Срок истёк», «Нет подписки».
  final String bigText;

  /// Строка под крупной: дата окончания или подсказка.
  final String? subText;

  /// «12,4 из 100 ГБ», «3,2 ГБ · Безлимит» или «Безлимит».
  final String? trafficText;

  /// 0..100; null — безлимит или нет данных.
  final double? trafficPercent;

  /// «2 из 3»; null — лимит неизвестен.
  final String? devicesText;

  /// 0..100; null — нет данных.
  final double? devicesPercent;

  /// Предупреждение под полосами.
  final String? warningText;

  /// Подпись главной кнопки.
  final String? ctaText;

  const SubscriptionSummary({
    required this.level,
    required this.statusLabel,
    required this.tariff,
    this.planBadge,
    required this.bigText,
    this.subText,
    this.trafficText,
    this.trafficPercent,
    this.devicesText,
    this.devicesPercent,
    this.warningText,
    this.ctaText,
  });

  /// Собирает карточку из сессии и (необязательно) списка устройств ключа.
  static SubscriptionSummary build({
    required AccountSessionResponse session,
    KeyDevicesResponse? devices,
    DateTime? now,
  }) {
    final moment = now ?? DateTime.now();
    final key = currentKey(session.keys, moment);
    if (key == null) {
      return const SubscriptionSummary(
        level: SubscriptionLevel.none,
        statusLabel: 'Без подписки',
        tariff: '',
        bigText: 'Нет подписки',
        warningText:
            'Подписка ещё не оформлена — выберите тариф и подключитесь за минуту.',
        ctaText: 'Оформить подписку',
      );
    }
    final expires = key.expiresAt;
    final date = expires == null ? null : _date(expires);
    if (!key.isActive || (expires != null && !expires.isAfter(moment))) {
      return SubscriptionSummary(
        level: SubscriptionLevel.expired,
        statusLabel: 'Истекла',
        tariff: _tariff(key),
        planBadge: _badge(key),
        bigText: 'Срок истёк',
        subText: date == null ? null : 'был до $date',
        trafficText: _traffic(key),
        warningText: 'Продлите, чтобы снова подключиться.',
        ctaText: 'Продлить',
      );
    }
    final days = expires?.difference(moment).inDays;
    final expiring = days != null && days <= 7;
    String? devicesText;
    double? devicesPercent;
    if (devices != null && devices.maxDevices > 0) {
      devicesText = '${devices.currentCount} из ${devices.maxDevices}';
      devicesPercent = devices.currentCount * 100 / devices.maxDevices;
    }
    return SubscriptionSummary(
      level: expiring ? SubscriptionLevel.expiring : SubscriptionLevel.active,
      statusLabel: expiring ? 'Истекает' : 'Активна',
      tariff: _tariff(key),
      planBadge: _badge(key),
      bigText: days == null
          ? 'Активна'
          : days == 0
              ? 'Меньше суток'
              : '$days ${daysWord(days)}',
      subText: date == null ? null : 'до $date',
      trafficText: _traffic(key),
      trafficPercent: _trafficPercent(key),
      devicesText: devicesText,
      devicesPercent: devicesPercent,
      warningText: expiring ? 'Продлите заранее — доступ не прервётся.' : null,
      ctaText: 'Продлить',
    );
  }

  /// Текущий ключ: выбранный, иначе самый долгий живой, иначе первый
  /// (сервер отдаёт ключи по убыванию срока — как [Android: Account.pickKey]).
  static AccountKeyDto? currentKey(List<AccountKeyDto> keys, DateTime now) {
    if (keys.isEmpty) return null;
    AccountKeyDto? best;
    for (final key in keys) {
      final alive = key.isActive &&
          (key.expiresAt == null || key.expiresAt!.isAfter(now));
      if (!alive) continue;
      if (best == null ||
          (key.expiresAt != null &&
              (best.expiresAt == null ||
                  key.expiresAt!.isAfter(best.expiresAt!)))) {
        best = key;
      }
    }
    return best ?? keys.first;
  }

  static String _tariff(AccountKeyDto key) {
    final name = key.tariffName;
    if (name != null && name.trim().isNotEmpty) return name.trim();
    return key.displayName.trim().isEmpty
        ? 'Тариф ECLIPSE'
        : key.displayName.trim();
  }

  static String? _badge(AccountKeyDto key) {
    if (key.isAdminGranted) return 'Выдана администратором';
    if (key.isPremium) return 'Premium';
    if (key.isTrial) return 'Пробный';
    return null;
  }

  static String _traffic(AccountKeyDto key) {
    final used = formatGb(key.trafficUsed);
    if (key.trafficLimitGb != null) {
      return '$used из ${formatGb(key.trafficLimit)} ГБ';
    }
    return used == '0' ? 'Безлимит' : '$used ГБ · Безлимит';
  }

  static double? _trafficPercent(AccountKeyDto key) {
    if (key.trafficLimit <= 0) return null;
    return (key.trafficUsed * 100 / key.trafficLimit).clamp(0, 100).toDouble();
  }

  static String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }

  /// 123456789 → «0,11»; 5.5 ГБ → «5,5»; 100 ГБ → «100».
  static String formatGb(int bytes) {
    if (bytes <= 0) return '0';
    final gb = bytes / (1024 * 1024 * 1024);
    final text = gb >= 10
        ? gb.toStringAsFixed(0)
        : gb >= 1
            ? gb.toStringAsFixed(1)
            : gb.toStringAsFixed(2);
    return text.replaceAll('.', ',');
  }

  /// «день», «дня», «дней» — без «1 дней».
  static String daysWord(int n) {
    final n10 = n % 10;
    final n100 = n % 100;
    if (n10 == 1 && n100 != 11) return 'день';
    if (n10 >= 2 && n10 <= 4 && (n100 < 12 || n100 > 14)) return 'дня';
    return 'дней';
  }
}
