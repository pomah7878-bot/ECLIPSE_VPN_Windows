import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';

/// Способы входа через соцсети, реально включённые в боте.
///
/// Источник истины — /api/public/oauth/providers: бэкенд уже учитывает
/// переключатели Google/Яндекс и наличие ключей OAuth. Если способ выключен,
/// приложение не показывает кнопку и не даёт начать вход по старой ссылке.
class OAuthProvidersService {
  static final OAuthProvidersService instance = OAuthProvidersService._internal();
  OAuthProvidersService._internal();

  static const _cacheKey = 'oauth_providers';
  static const _cacheTimeKey = 'oauth_providers_ts';
  static const _ttl = Duration(hours: 6);

  final ValueNotifier<Set<String>> providers = ValueNotifier<Set<String>>(<String>{});

  /// Приводит ответ /api/public/oauth/providers к набору идентификаторов.
  static Set<String> parseProviders(dynamic data) {
    if (data is! Map<String, dynamic>) return <String>{};
    final raw = data['providers'];
    if (raw is! List) return <String>{};
    return raw.map((e) => e.toString().toLowerCase().trim()).toSet();
  }

  bool enabled(String provider) => providers.value.contains(provider.toLowerCase());

  /// Вызывается один раз из main() после ApiClient.init().
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(_cacheKey);
    final ts = prefs.getInt(_cacheTimeKey) ?? 0;
    if (cached != null &&
        DateTime.now().millisecondsSinceEpoch - ts < _ttl.inMilliseconds) {
      // Показываем кэш сразу, но всё равно обновляем: выключенный в боте
      // способ должен исчезнуть при следующем запуске приложения.
      providers.value = cached.map((p) => p.toLowerCase()).toSet();
    }
    // Не блокируем запуск приложения ожиданием сети.
    unawaited(refresh());
  }

  Future<void> refresh() async {
    try {
      final response = await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      )).get('${ApiClient.baseUrl}/api/public/oauth/providers');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        providers.value = parseProviders(data);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_cacheKey, providers.value.toList());
        await prefs.setInt(_cacheTimeKey, DateTime.now().millisecondsSinceEpoch);
      }
    } catch (e) {
      debugPrint('[OAuthProviders] $e');
      // Нет сети — кнопки соцвхода скрыты, как и в Android-приложении.
    }
  }
}
