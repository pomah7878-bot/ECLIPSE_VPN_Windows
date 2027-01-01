import 'package:eclipse_vpn_windows/core/services/settings_service.dart';
import 'package:eclipse_vpn_windows/core/services/subscription_service.dart';
import 'package:eclipse_vpn_windows/core/services/vpn_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('выбор сервера сохраняется и сбрасывается', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await settings.init();

    expect(settings.selectedServerName, isNull);
    await settings.setSelectedServerName('Германия · Reality');
    expect(settings.selectedServerName, 'Германия · Reality');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('selected_server_name'), 'Германия · Reality');

    await settings.setSelectedServerName(null);
    expect(settings.selectedServerName, isNull);
    expect(prefs.getString('selected_server_name'), isNull);
  });

  test('выбранный сервер применяется, иначе остаётся первый (автоподбор)', () {
    final servers = [
      SubscriptionServer(name: 'Финляндия · Reality', link: 'vless://first'),
      SubscriptionServer(name: 'Германия · Reality', link: 'vless://second'),
    ];

    expect(VpnService.pickServer(servers, null).link, 'vless://first');
    expect(VpnService.pickServer(servers, '').link, 'vless://first');
    expect(VpnService.pickServer(servers, 'Германия · Reality').link,
        'vless://second');
    expect(VpnService.pickServer(servers, 'Неизвестный сервер').link,
        'vless://first');
  });

  test('для подключения остальные серверы идут запасными в исходном порядке',
      () {
    final servers = [
      SubscriptionServer(name: 'Финляндия · Reality', link: 'vless://first'),
      SubscriptionServer(name: 'Германия · Reality', link: 'vless://second'),
      SubscriptionServer(name: 'Румыния · Reality', link: 'vless://third'),
    ];

    expect(
      VpnService.rankServers(servers, 'Германия · Reality')
          .map((s) => s.link)
          .toList(),
      ['vless://second', 'vless://first', 'vless://third'],
    );
    expect(
      VpnService.rankServers(servers, null).map((s) => s.link).toList(),
      ['vless://first', 'vless://second', 'vless://third'],
    );
    expect(
      VpnService.rankServers(servers, 'Неизвестный сервер')
          .map((s) => s.link)
          .toList(),
      ['vless://first', 'vless://second', 'vless://third'],
    );
    expect(VpnService.rankServers(const [], null), isEmpty);
  });

  test('дубликаты одной ссылки не перебираются дважды', () {
    final servers = [
      SubscriptionServer(name: 'Финляндия · Reality', link: 'vless://same'),
      SubscriptionServer(name: 'Финляндия · Резерв', link: 'vless://same'),
      SubscriptionServer(name: 'Германия · Reality', link: 'vless://other'),
    ];

    final ranked = VpnService.rankServers(servers, null);
    expect(
        ranked.map((s) => s.link).toList(), ['vless://same', 'vless://other']);
    expect(ranked.first.name, 'Финляндия · Reality');
  });
}
