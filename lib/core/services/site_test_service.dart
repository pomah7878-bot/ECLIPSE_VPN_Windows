import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Connectivity check for the services users actually care about.
/// Requests go through the active VPN tunnel; no cookies or account headers are sent.
class SiteTestService {
  SiteTestService._();

  static final SiteTestService instance = SiteTestService._();

  // Several lightweight endpoints per service: one slow or blocked URL must not
  // produce a false red row when the site actually works in the browser.
  static const List<SiteTestTarget> targets = [
    SiteTestTarget('Google', [
      'https://www.google.com/generate_204',
      'https://www.gstatic.com/generate_204',
    ]),
    SiteTestTarget('YouTube', [
      'https://www.youtube.com/generate_204',
      'https://www.youtube.com/',
      'https://i.ytimg.com/',
    ]),
    SiteTestTarget('Telegram', [
      'https://telegram.org/',
      'https://t.me/',
      'https://api.telegram.org/',
    ]),
    SiteTestTarget('Discord', [
      'https://discord.com/api/v9/gateway',
      'https://status.discord.com/',
      'https://discord.com/',
    ]),
    SiteTestTarget('Cloudflare', [
      'https://www.cloudflare.com/cdn-cgi/trace',
      'https://cloudflare.com/',
    ]),
  ];

  static const Duration timeout = Duration(seconds: 12);

  /// Один Dio на все проверки: новый экземпляр на каждый URL копил idle-сокеты.
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: timeout,
    receiveTimeout: timeout,
    validateStatus: (code) => true,
    headers: {
      'Accept': '*/*',
      'Connection': 'close',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36',
    },
  ));

  final ValueNotifier<List<SiteTestResult>> results = ValueNotifier<List<SiteTestResult>>([]);
  final ValueNotifier<bool> checking = ValueNotifier<bool>(false);

  String get summary {
    final list = results.value;
    if (list.isEmpty) {
      return checking.value ? 'проверяем…' : 'не проверялось';
    }
    final ok = list.where((r) => r.ok).length;
    return '$ok из ${list.length} доступны';
  }

  Future<void> run() async {
    if (checking.value) {
      return;
    }
    checking.value = true;
    results.value = [];
    final collected = <SiteTestResult>[];
    for (final target in targets) {
      collected.add(await _check(target));
      results.value = List<SiteTestResult>.from(collected);
    }
    checking.value = false;
  }

  Future<SiteTestResult> _check(SiteTestTarget target) async {
    SiteTestResult? lastFailure;
    for (final url in target.urls) {
      final started = DateTime.now();
      try {
        final response = await _dio.get(url);
        final code = response.statusCode ?? 0;
        // 5xx means the request was refused; 403/404 still means the site was reachable.
        final ok = code > 0 && code < 500;
        final result = SiteTestResult(
          target: target,
          ok: ok,
          code: code,
          ms: DateTime.now().difference(started).inMilliseconds,
        );
        if (ok) {
          return result;
        }
        lastFailure = result;
      } catch (_) {
        lastFailure = SiteTestResult(
          target: target,
          ok: false,
          code: 0,
          ms: DateTime.now().difference(started).inMilliseconds,
        );
      }
    }
    return lastFailure ??
        SiteTestResult(target: target, ok: false, code: 0, ms: 0);
  }
}

class SiteTestTarget {
  final String name;
  final List<String> urls;

  const SiteTestTarget(this.name, this.urls);
}

class SiteTestResult {
  final SiteTestTarget target;
  final bool ok;
  final int code;
  final int ms;

  const SiteTestResult({
    required this.target,
    required this.ok,
    required this.code,
    required this.ms,
  });

  String get detail {
    if (ok) {
      return code == 204 ? '$ms мс' : '$ms мс · HTTP $code';
    }
    return code > 0 ? 'HTTP $code' : 'нет ответа';
  }
}
