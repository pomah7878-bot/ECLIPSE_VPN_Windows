import 'package:eclipse_vpn_windows/core/services/ad_block_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ad list format is shared across clients', () {
    const text = '# comment\n'
        '||ads.example.com^\n'
        '*.tracker.example.org\n'
        '0.0.0.0 hosts.example.net\n'
        '!doubleclick.net\n'
        'not a domain\n';
    final parsed = AdBlockService.parse(text);
    expect(parsed, contains('ads.example.com'));
    expect(parsed, contains('tracker.example.org'));
    expect(parsed, contains('hosts.example.net'));
    expect(parsed, contains('!doubleclick.net'));
    expect(parsed, isNot(contains('not a domain')));
    expect(AdBlockService.normalize('.Ads.Example.Com.'), 'ads.example.com');
    expect(AdBlockService.normalize('hello'), isNull);
  });

  test('default list has 52 domains', () {
    expect(AdBlockService.defaultDomains.length, 52);
    expect(AdBlockService.defaultDomains, contains('doubleclick.net'));
  });
}
