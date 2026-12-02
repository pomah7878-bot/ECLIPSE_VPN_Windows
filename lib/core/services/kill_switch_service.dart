import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_service.dart';
import 'vpn_service.dart';

/// Kill Switch для Windows.
///
/// Включается только явно. Пока защита активна, исходящий трафик разрешён
/// только ECLIPSE, sing-box и системному DNS/DHCP. При выходе из приложения
/// правила снимаются, а при следующем запуске выполняется восстановление —
/// чтобы сбой не оставил компьютер без сети.
class KillSwitchService {
  static final KillSwitchService _instance = KillSwitchService._internal();
  factory KillSwitchService() => _instance;
  KillSwitchService._internal();

  static const _ruleApp = 'ECLIPSE VPN Kill Switch App';
  static const _ruleCore = 'ECLIPSE VPN Kill Switch Core';
  static const _ruleDnsUdp = 'ECLIPSE VPN Kill Switch DNS UDP';
  static const _ruleDnsTcp = 'ECLIPSE VPN Kill Switch DNS TCP';
  static const _ruleDhcp = 'ECLIPSE VPN Kill Switch DHCP';
  static const _ruleLan = 'ECLIPSE VPN Kill Switch LAN';
  static const _markerKey = 'kill_switch_active';

  bool _active = false;
  bool get active => _active;
  bool get enabled => SettingsService().killSwitchEnabled;

  Future<void> _setMarker(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_markerKey, value);
  }

  Future<bool> _hasMarker() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_markerKey) ?? false;
  }

  Future<bool> isAdministrator() async {
    try {
      final result = await Process.run('net', ['session']);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// Вызывается при старте: снимает возможные правила прошлого сбоя.
  Future<void> recoverOnStartup() async {
    if (!Platform.isWindows) return;
    if (!await _hasMarker()) return;
    await _restore(quiet: true, force: true);
  }

  Future<void> enable() async {
    if (!await isAdministrator()) {
      throw const KillSwitchException('Нужны права администратора');
    }
    await SettingsService().setKillSwitch(true);
    if (VpnService().isConnected) {
      try {
        await _apply();
      } catch (_) {
        await SettingsService().setKillSwitch(false);
        rethrow;
      }
    }
  }

  Future<void> disable() async {
    await SettingsService().setKillSwitch(false);
    await _restore(quiet: false);
  }

  /// Вызывается после успешного подключения VPN.
  Future<void> onConnected() async {
    if (!enabled || _active) return;
    try {
      await _apply();
    } catch (_) {
      await SettingsService().setKillSwitch(false);
      rethrow;
    }
  }

  /// Вызывается при выходе из приложения.
  Future<void> onExit() async {
    await _restore(quiet: true);
  }

  Future<void> _apply() async {
    if (!Platform.isWindows) return;
    final exe = Platform.resolvedExecutable;
    // Тот же поиск ядра, что и у VpnService: портативная раскладка кладёт
    // sing-box в подкаталог, и жёсткий путь рядом с exe ломал Kill Switch.
    final core = VpnService.findSingBoxExe();
    final systemRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    final svchost = p.join(systemRoot, 'System32', 'svchost.exe');
    if (core == null) {
      throw const KillSwitchException('sing-box.exe не найден');
    }
    if (!File(svchost).existsSync()) {
      throw const KillSwitchException('Системный DNS не найден');
    }

    await _deleteRules();
    final okApp = await _addProgramRule(_ruleApp, exe);
    final okCore = await _addProgramRule(_ruleCore, core);
    final okDns = await _addServiceRule(_ruleDnsUdp, svchost, 'udp', 53) &&
        await _addServiceRule(_ruleDnsTcp, svchost, 'tcp', 53);
    final okDhcp = await _addServiceRule(_ruleDhcp, svchost, 'udp', 67);
    final okLan = await _addLanRule();
    if (!okApp || !okCore || !okDns || !okDhcp || !okLan) {
      await _deleteRules();
      throw const KillSwitchException('Не удалось создать правила Firewall');
    }

    // Маркер ставим ДО смены политики: если приложение упадёт между этими
    // шагами, следующий запуск всё равно снимет блокировку.
    await _savePolicy();
    await _setMarker(true);
    final result = await Process.run('netsh', [
      'advfirewall',
      'set',
      'allprofiles',
      'firewallpolicy',
      'blockinbound,blockoutbound',
    ]);
    if (result.exitCode != 0) {
      await _deleteRules();
      await _setMarker(false);
      throw const KillSwitchException('Не удалось включить блокировку');
    }
    _active = true;
  }

  Future<void> _restore({required bool quiet, bool force = false}) async {
    if (!Platform.isWindows) return;
    if (!_active && !force) return;
    var restored = false;
    try {
      await _deleteRules();
      restored = await _restorePolicy();
      if (!restored) {
        throw const KillSwitchException('Firewall не подтвердил снятие блокировки');
      }
    } catch (e) {
      if (!quiet) throw KillSwitchException('Не удалось снять блокировку: $e');
    } finally {
      _active = !restored;
      // Маркер снимаем только при успешном восстановлении: иначе следующий
      // запуск должен повторить попытку, а не оставить пользователя без сети.
      if (restored) {
        await _setMarker(false);
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_policyKey);
      }
    }
  }

  static const _policyKey = 'kill_switch_saved_policy';

  /// Исходная политика брандмауэра читается из реестра (не зависит от языка ОС)
  /// и сохраняется в prefs: Kill Switch обязан вернуть её, а не навязать свою.
  Future<void> _savePolicy() async {
    final policy = <String, String>{};
    const profiles = {
      'DomainProfile': 'domainprofile',
      'StandardProfile': 'privateprofile',
      'PublicProfile': 'publicprofile',
    };
    for (final entry in profiles.entries) {
      final key =
          'HKLM\\SYSTEM\\CurrentControlSet\\Services\\SharedAccess\\Parameters\\FirewallPolicy\\${entry.key}';
      final inbound = await _regAction(key, 'DefaultInboundAction', 1);
      final outbound = await _regAction(key, 'DefaultOutboundAction', 0);
      policy[entry.value] =
          '${inbound == 1 ? 'blockinbound' : 'allowinbound'},${outbound == 1 ? 'blockoutbound' : 'allowoutbound'}';
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_policyKey, jsonEncode(policy));
  }

  Future<int> _regAction(String key, String value, int fallback) async {
    try {
      final r = await Process.run('reg', ['query', key, '/v', value]);
      if (r.exitCode != 0) return fallback;
      final m = RegExp(r'REG_DWORD\s+0x([0-9a-fA-F]+)').firstMatch('${r.stdout}');
      return m == null ? fallback : (int.tryParse(m.group(1)!, radix: 16) ?? fallback);
    } catch (_) {
      return fallback;
    }
  }

  Future<bool> _restorePolicy() async {
    Map<String, String>? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_policyKey);
      if (raw != null) saved = Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {}
    if (saved == null || saved.isEmpty) {
      final r = await Process.run('netsh', [
        'advfirewall', 'set', 'allprofiles', 'firewallpolicy', 'blockinbound,allowoutbound',
      ]);
      return r.exitCode == 0;
    }
    var ok = true;
    for (final entry in saved.entries) {
      final r = await Process.run('netsh', [
        'advfirewall', 'set', entry.key, 'firewallpolicy', entry.value,
      ]);
      ok = ok && r.exitCode == 0;
    }
    return ok;
  }

  Future<void> _deleteRules() async {
    for (final name in [_ruleApp, _ruleCore, _ruleDnsUdp, _ruleDnsTcp, _ruleDhcp, _ruleLan]) {
      await Process.run('netsh', [
        'advfirewall',
        'firewall',
        'delete',
        'rule',
        'name=$name',
      ]);
    }
  }

  Future<bool> _addProgramRule(String name, String program) async {
    final result = await Process.run('netsh', [
      'advfirewall',
      'firewall',
      'add',
      'rule',
      'name=$name',
      'dir=out',
      'action=allow',
      'program="$program"',
      'enable=yes',
      'profile=any',
    ]);
    return result.exitCode == 0;
  }

  Future<bool> _addServiceRule(
    String name,
    String program,
    String protocol,
    int remotePort,
  ) async {
    final result = await Process.run('netsh', [
      'advfirewall',
      'firewall',
      'add',
      'rule',
      'name=$name',
      'dir=out',
      'action=allow',
      'program="$program"',
      'protocol=$protocol',
      'remoteport=$remotePort',
      'enable=yes',
      'profile=any',
    ]);
    return result.exitCode == 0;
  }

  Future<bool> _addLanRule() async {
    final result = await Process.run('netsh', [
      'advfirewall',
      'firewall',
      'add',
      'rule',
      'name=$_ruleLan',
      'dir=out',
      'action=allow',
      'remoteip=localsubnet',
      'enable=yes',
      'profile=any',
    ]);
    return result.exitCode == 0;
  }
}

class KillSwitchException implements Exception {
  final String message;
  const KillSwitchException(this.message);

  @override
  String toString() => message;
}
