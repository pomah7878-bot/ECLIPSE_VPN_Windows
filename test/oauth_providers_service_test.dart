import 'package:eclipse_vpn_windows/core/services/oauth_providers_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('disabled providers are absent, so the app hides their buttons', () {
    final list = OAuthProvidersService.parseProviders({
      'providers': ['google'],
    });
    expect(list, contains('google'));
    expect(list, isNot(contains('yandex')));

    final empty = OAuthProvidersService.parseProviders({'providers': []});
    expect(empty, isEmpty);
  });

  test('provider ids are normalized', () {
    final list = OAuthProvidersService.parseProviders({
      'providers': [' GOOGLE ', 'Yandex'],
    });
    expect(list, {'google', 'yandex'});
  });
}
