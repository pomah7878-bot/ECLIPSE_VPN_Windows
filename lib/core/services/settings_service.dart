import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'config_generator.dart';

/// Пользовательские настройки (persistent).
class SettingsService {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  static const _keyRoutingMode = 'routing_mode';
  static const _keyAutostart = 'autostart_enabled';
  static const _keyAutoConnect = 'autoconnect_enabled';
  static const _keyNotifications = 'notifications_enabled';
  static const _keyKillSwitch = 'kill_switch_enabled';
  static const _keyDeviceId = 'device_id';
  static const _keySelectedServer = 'selected_server_name';

  SharedPreferences? _prefs;
  RoutingMode _routingMode = RoutingMode.smart;
  bool _autostart = false;
  bool _autoConnect = false;
  bool _notifications = true;
  bool _killSwitch = false;
  String _deviceId = '';
  String? _selectedServerName;

  RoutingMode get routingMode => _routingMode;
  bool get autostartEnabled => _autostart;
  bool get autoConnectEnabled => _autoConnect;
  bool get notificationsEnabled => _notifications;
  bool get killSwitchEnabled => _killSwitch;

  /// Выбранный вручную сервер. null — автоматический выбор (первый сервер
  /// подписки), как и раньше.
  String? get selectedServerName => _selectedServerName;

  /// Стабильный идентификатор устройства (шлётся в X-HWID при запросе подписки).
  String get deviceId => _deviceId;

  /// Должен быть вызван один раз из main().
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _routingMode = RoutingModeX.fromId(_prefs?.getString(_keyRoutingMode));
    _autostart = _prefs?.getBool(_keyAutostart) ?? false;
    _autoConnect = _prefs?.getBool(_keyAutoConnect) ?? false;
    _notifications = _prefs?.getBool(_keyNotifications) ?? true;
    _killSwitch = _prefs?.getBool(_keyKillSwitch) ?? false;
    _deviceId = _prefs?.getString(_keyDeviceId) ?? '';
    final selectedServer = _prefs?.getString(_keySelectedServer);
    _selectedServerName = (selectedServer == null || selectedServer.isEmpty)
        ? null
        : selectedServer;
    if (_deviceId.isEmpty) {
      _deviceId = _generateDeviceId();
      await _prefs?.setString(_keyDeviceId, _deviceId);
    }
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> setRoutingMode(RoutingMode mode) async {
    _routingMode = mode;
    await _prefs?.setString(_keyRoutingMode, mode.id);
  }

  Future<void> setAutostart(bool value) async {
    _autostart = value;
    await _prefs?.setBool(_keyAutostart, value);
  }

  Future<void> setAutoConnect(bool value) async {
    _autoConnect = value;
    await _prefs?.setBool(_keyAutoConnect, value);
  }

  Future<void> setNotifications(bool value) async {
    _notifications = value;
    await _prefs?.setBool(_keyNotifications, value);
  }

  Future<void> setKillSwitch(bool value) async {
    _killSwitch = value;
    await _prefs?.setBool(_keyKillSwitch, value);
  }

  Future<void> setSelectedServerName(String? name) async {
    final value = (name == null || name.trim().isEmpty) ? null : name.trim();
    _selectedServerName = value;
    if (value == null) {
      await _prefs?.remove(_keySelectedServer);
    } else {
      await _prefs?.setString(_keySelectedServer, value);
    }
  }
}
