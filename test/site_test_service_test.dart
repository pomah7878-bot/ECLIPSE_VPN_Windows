import 'package:flutter_test/flutter_test.dart';

import 'package:eclipse_vpn_windows/core/services/site_test_service.dart';

void main() {
  test('summary counts only reachable sites', () {
    final service = SiteTestService.instance;
    service.results.value = [];
    expect(service.summary, 'не проверялось');

    service.results.value = [
      const SiteTestResult(
        target: SiteTestTarget('a', ['https://a.example']),
        ok: true,
        code: 200,
        ms: 12,
      ),
      const SiteTestResult(
        target: SiteTestTarget('b', ['https://b.example']),
        ok: false,
        code: 0,
        ms: 30,
      ),
    ];
    expect(service.summary, '1 из 2 доступны');
    service.results.value = [];
  });
}
