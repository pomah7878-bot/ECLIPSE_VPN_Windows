import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Connectivity check for the services users actually care about.
/// Requests go through the active VPN tunnel; no cookies or account headers are sent.
class SiteTestService {
  SiteTestService._();

  static final SiteTestService instance = SiteTestService._();

  static const List<SiteTestTarget> targets = [
    SiteTestTarget('Google', 'https://www.google.com/generate_204'),
    SiteTestTarget('YouTube', 'https://www.youtube.com/'),
    SiteTestTarget('Telegram', 'https://telegram.org/'),
    SiteTestTarget('Discord', 'https://discord.com/'),
    SiteTestTarget('Cloudflare', 'https://www.cloudflare.com/cdn-cgi/trace'),
  ];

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
    final started = DateTime.now();
    try {
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
        validateStatus: (code) => true,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36',
        },
      ));
      final response = await dio.get(target.url);
      final code = response.statusCode ?? 0;
      // 5xx means the request was refused; 403/404 still means the site was reachable.
      final ok = code > 0 && code < 500;
      return SiteTestResult(
        target: target,
        ok: ok,
        code: code,
        ms: DateTime.now().difference(started).inMilliseconds,
      );
    } catch (_) {
      return SiteTestResult(
        target: target,
        ok: false,
        code: 0,
        ms: DateTime.now().difference(started).inMilliseconds,
      );
    }
  }
}

class SiteTestTarget {
  final String name;
  final String url;

  const SiteTestTarget(this.name, this.url);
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
