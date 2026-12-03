import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'adblock_sync_service.dart';

/// Единые списки рекламы и трекеров: базовый набор одинаков на телефоне, TV и Windows.
///
/// В Windows домены блокируются правилом route с действием reject: соединение
/// разрывается до установки, без правки системного hosts-файла.
class AdBlockService {
  static final AdBlockService _instance = AdBlockService._internal();
  factory AdBlockService() => _instance;
  AdBlockService._internal();

  static const _keyEnabled = 'adblock_enabled';
  static const _keyCustom = 'adblock_custom';
  static const _keyImported = 'adblock_imported';
  static const _maxDomains = 10000;

  /// Базовый список, идентичный в телефоне и TV.
  static const List<String> defaultDomains = [
    'doubleclick.net', 'googleadservices.com', 'googlesyndication.com',
    'googleads.g.doubleclick.net', 'pubads.g.doubleclick.net',
    'securepubads.g.doubleclick.net', 'pagead2.googlesyndication.com',
    'tpc.googlesyndication.com', 'ad.doubleclick.net', 'static.doubleclick.net',
    's0.2mdn.net', 's1.2mdn.net', 's2.2mdn.net', 'imasdk.googleapis.com',
    'adservice.google.com', 'ads.youtube.com', 'googleads4.g.doubleclick.net',
    'adserver.com', 'ads.yahoo.com', 'advertising.com', 'adnxs.com',
    'rubiconproject.com', 'pubmatic.com', 'openx.net', 'criteo.com',
    'criteo.net', 'taboola.com', 'outbrain.com', 'ads.tiktok.com',
    'ads-api.tiktok.com', 'analytics.tiktok.com', 'app-measurement.com',
    'firebase-settings.crashlytics.com', 'scorecardresearch.com',
    'doubleverify.com', 'moatads.com', 'adsafeprotected.com', 'adcolony.com',
    'applovin.com', 'unityads.unity3d.com', 'vungle.com', 'ironsrc.com',
    'supersonicads.com', 'chartboost.com', 'inmobi.com', 'mopub.com',
    'amazon-adsystem.com', 'aax.amazon-adsystem.com', 'ads.linkedin.com',
    'an.facebook.com', 'graph.facebook.com', 'connect.facebook.net',
  ];

  SharedPreferences? _prefs;
  bool _enabled = true;
  List<String> _resolved = List<String>.unmodifiable(defaultDomains);

  bool get enabled => _enabled;
  int get ruleCount => _resolved.length;
  List<String> get domains => List<String>.unmodifiable(_resolved);
  String get defaultText => defaultDomains.join('\n');
  String get customText => _prefs?.getString(_keyCustom) ?? '';
  String get importedText => _prefs?.getString(_keyImported) ?? '';

  Future<void> syncAccount() async {
    final data = await AdBlockSyncService.instance.fetch();
    if (data == null) return;
    await setEnabled(data['enabled'] == true);
    await setCustom((data['custom'] ?? '').toString());
    await setImported((data['imported'] ?? '').toString());
  }

  /// Pushes local lists after any edit; offline/expired sessions are ignored.
  Future<void> pushToAccount() => AdBlockSyncService.instance.push(
        enabled: enabled,
        custom: customText,
        imported: importedText,
      );

  /// Вызывается один раз из main().
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _enabled = _prefs?.getBool(_keyEnabled) ?? true;
    _recompute();
    unawaited(syncAccount());
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    await _prefs?.setBool(_keyEnabled, value);
  }

  Future<void> setCustom(String text) async {
    await _prefs?.setString(_keyCustom, text);
    _recompute();
  }

  Future<void> setImported(String text) async {
    await _prefs?.setString(_keyImported, text);
    _recompute();
  }

  void _recompute() {
    final set = <String>{...defaultDomains};
    final exclusions = <String>{};
    for (final rule in [...parse(customText), ...parse(importedText)]) {
      if (rule.startsWith('!')) {
        exclusions.add(rule.substring(1));
      } else {
        set.add(rule);
      }
    }
    set.removeAll(exclusions);
    final list = set.toList()..sort();
    _resolved = List<String>.unmodifiable(list);
  }

  /// Домены, которые реально попадут в конфиг (пусто, если блокировка выключена).
  List<String> activeDomains() => _enabled ? domains : const <String>[];

  /// Разбирает комментарии, hosts-записи, ||domain^, *.domain и исключения !domain.
  static List<String> parse(String? text) {
    final out = <String>[];
    if (text == null || text.isEmpty) return out;
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      var line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final comment = line.indexOf('#');
      if (comment > 0) line = line.substring(0, comment).trim();
      if (line.isEmpty) continue;
      final exclude = line.startsWith('!');
      if (exclude) line = line.substring(1).trim();
      if (line.startsWith('||')) line = line.substring(2);
      if (line.endsWith('^')) line = line.substring(0, line.length - 1);
      if (line.startsWith('*.')) line = line.substring(2);
      if (line.contains(RegExp(r'\s'))) line = line.split(RegExp(r'\s+')).last;
      final domain = normalize(line);
      if (domain == null) continue;
      final entry = exclude ? '!$domain' : domain;
      if (!out.contains(entry)) out.add(entry);
      if (out.length >= _maxDomains) break;
    }
    return out;
  }

  static String? normalize(String value) {
    var s = value.toLowerCase().trim();
    while (s.startsWith('.')) {
      s = s.substring(1);
    }
    while (s.endsWith('.')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.length < 4 || s.length > 253) return null;
    final re = RegExp(
        r'^(?=.{1,253}$)[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$');
    return re.hasMatch(s) ? s : null;
  }
}
