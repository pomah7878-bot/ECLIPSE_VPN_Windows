import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../api/auth_api.dart';
import '../api/keys_api.dart';
import 'config_generator.dart';
import 'ad_block_service.dart';
import 'import_service.dart';
import 'settings_service.dart';
import 'split_tunnel_service.dart';
import 'subscription_service.dart';

/// Состояние VPN-подключения.
enum VpnState { disconnected, connecting, connected, disconnecting, error }

/// Снимок состояния для UI.
class VpnStatus {
  final VpnState state;
  final String message;
  final String server;
  final double downloadMbps;
  final double uploadMbps;
  final int? pingMs;
  final Duration uptime;
  final bool reconnecting;

  const VpnStatus({
    required this.state,
    this.message = '',
    this.server = '',
    this.downloadMbps = 0,
    this.uploadMbps = 0,
    this.pingMs,
    this.uptime = Duration.zero,
    this.reconnecting = false,
  });

  bool get isConnected => state == VpnState.connected;
  bool get isConnecting =>
      state == VpnState.connecting || state == VpnState.disconnecting;
}

/// Управление VPN через sing-box.exe (TUN + wintun).
///
/// Цикл подключения:
/// 1. Сессия → активный ключ → inbound-конфиги сервера
/// 2. Парсинг ссылки (vless/vmess/trojan/hysteria2)
/// 3. Генерация конфига sing-box под выбранный режим маршрутизации
/// 4. Валидация `sing-box check` перед запуском
/// 5. Запуск процесса, мониторинг, реальная статистика трафика и пинга
class VpnService {
  static final VpnService _instance = VpnService._internal();
  factory VpnService() => _instance;
  VpnService._internal();

  static const int _maxLogLines = 400;
  static const String _tunName = ConfigGenerator.tunInterfaceName;

  Process? _process;
  VpnState _state = VpnState.disconnected;
  String _message = 'Отключено';
  String _server = '';
  DateTime? _connectedAt;
  Timer? _statsTimer;
  Timer? _pingTimer;
  Timer? _healthTimer;
  bool _healthChecking = false;
  int _healthFailures = 0;
  int _sessionId = 0;
  bool _autoReconnecting = false;
  bool _reconnecting = false;
  int? _pingMs;
  double _downMbps = 0;
  double _upMbps = 0;
  int _lastRecvBytes = 0;
  int _lastSentBytes = 0;
  DateTime? _lastStatsAt;
  final List<String> _logLines = [];
  Completer<bool>? _readyCompleter;

  /// Сколько ждём, пока ядро реально поднимется и загрузит geo-правила.
  static const Duration _startTimeout = Duration(seconds: 20);

  /// Сколько серверов подписки пробуем за одно подключение.
  static const int _maxConnectAttempts = 6;

  /// Как часто проверяем, что через уже поднятый туннель реально идёт трафик.
  static const Duration _healthInterval = Duration(seconds: 20);

  /// Сколько подряд неудачных проверок считаем обрывом (одна может совпасть
  /// со сменой сети или кратким сбоем на стороне сервера).
  static const int _healthFailureLimit = 2;

  /// Сколько раз пробуем восстановить подключение, прежде чем показать ошибку.
  static const int _maxAutoReconnectAttempts = 3;

  final _statusController = StreamController<VpnStatus>.broadcast();
  Stream<VpnStatus> get statusStream => _statusController.stream;

  VpnState get state => _state;
  bool get isConnected => _state == VpnState.connected;
  bool get isBusy =>
      _state == VpnState.connecting || _state == VpnState.disconnecting;
  String get logs => _logLines.join('\n');

  VpnStatus get currentStatus => VpnStatus(
        state: _state,
        message: _message,
        server: _server,
        downloadMbps: _downMbps,
        uploadMbps: _upMbps,
        pingMs: _pingMs,
        uptime: _connectedAt == null
            ? Duration.zero
            : DateTime.now().difference(_connectedAt!),
        reconnecting: _reconnecting,
      );

  /// Порядок перебора серверов. Выбранный вручную сервер идёт первым, остальные
  /// остаются запасными — если он недоступен, подключение не должно пропадать.
  /// Дубликаты ссылок (одна и та же нода под разными именами) отбрасываются.
  static List<SubscriptionServer> rankServers(
    List<SubscriptionServer> servers,
    String? selectedName,
  ) {
    if (servers.isEmpty) return const [];
    final ordered = <SubscriptionServer>[];
    final seen = <String>{};
    void add(SubscriptionServer server) {
      if (seen.add(server.link)) ordered.add(server);
    }

    if (selectedName != null && selectedName.isNotEmpty) {
      for (final server in servers) {
        if (server.name == selectedName) {
          add(server);
          break;
        }
      }
    }
    servers.forEach(add);
    return ordered;
  }

  /// Предпочитает выбранный вручную сервер, иначе — первый сервер подписки.
  static SubscriptionServer pickServer(
    List<SubscriptionServer> servers,
    String? selectedName,
  ) {
    return rankServers(servers, selectedName).first;
  }

  /// Имена реальных серверов текущего источника: импорт, подписка ключа
  /// или fallback через inbounds API. Используется только для выбора в UI.
  Future<List<String>> availableServerNames() async {
    final names = <String>[];
    try {
      final importedBody = ImportService().body;
      final importedUrl = ImportService().url;
      if (importedBody != null && importedBody.isNotEmpty) {
        names.addAll(SubscriptionService.parseBody(importedBody)
            .map((s) => s.name)
            .where((n) => n.trim().isNotEmpty));
      } else if (importedUrl != null && importedUrl.isNotEmpty) {
        if (importedUrl.startsWith('http://') ||
            importedUrl.startsWith('https://')) {
          names.addAll((await SubscriptionService().fetch(importedUrl))
              .map((s) => s.name)
              .where((n) => n.trim().isNotEmpty));
        }
      } else {
        final session = await AuthApi().getSession();
        if (session == null || !session.loggedIn || session.keys.isEmpty) {
          return const [];
        }
        final key = session.keys.firstWhere(
          (k) => k.isActive,
          orElse: () => session.keys.first,
        );
        final subUrl = key.subUrl;
        if (subUrl != null && subUrl.isNotEmpty) {
          try {
            names.addAll((await SubscriptionService().fetch(subUrl))
                .map((s) => s.name)
                .where((n) => n.trim().isNotEmpty));
          } catch (_) {
            // Ниже — fallback через inbounds API, как при подключении.
          }
        }
        if (names.isEmpty) {
          final inbounds = await KeysApi().getKeyInbounds(key.keyId);
          names.addAll(inbounds
              .map((i) => i.remark ?? '')
              .where((n) => n.trim().isNotEmpty));
        }
      }
    } catch (_) {
      return const [];
    }
    final unique = <String>[];
    for (final name in names) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty && !unique.contains(trimmed)) unique.add(trimmed);
    }
    return unique;
  }

  // ==================== ПОДКЛЮЧЕНИЕ ====================

  /// [reconnect] — внутренний вызов из автопереподключения: он имеет право
  /// прервать «подключённое» состояние, в котором туннель уже не отвечает.
  Future<bool> connect({bool reconnect = false}) async {
    if (_autoReconnecting && !reconnect) return false;
    if (reconnect) {
      if (_state == VpnState.disconnecting) return false;
    } else if (isBusy || isConnected) {
      return false;
    }
    if (!reconnect) _reconnecting = false;

    _setState(
      VpnState.connecting,
      reconnect ? 'Переподключение...' : 'Проверка прав...',
      reconnecting: reconnect,
    );
    _logLines.clear();

    try {
      // 0. Права администратора (нужны для TUN-адаптера)
      if (!await _isAdministrator()) {
        _log('ERROR: приложение запущено без прав администратора');
        _setState(VpnState.error,
            'Нужны права администратора.\nПерезапустите приложение от имени администратора.');
        return false;
      }

      // 1. Импортированная подписка или сессия и активный ключ
      _setState(VpnState.connecting, 'Проверка ключей...');
      final importedUrl = ImportService().url;
      final importedBody = ImportService().body;
      var candidates = <SubscriptionServer>[];
      if (importedBody != null && importedBody.isNotEmpty) {
        _setState(VpnState.connecting, 'Получение сервера...');
        final servers = SubscriptionService.parseBody(importedBody);
        if (servers.isEmpty) {
          _setState(VpnState.error, 'В подписке с телефона нет серверов');
          return false;
        }
        candidates = servers;
        _log('Импорт с телефона: серверов ${servers.length}');
      } else if (importedUrl != null && importedUrl.isNotEmpty) {
        _setState(VpnState.connecting, 'Получение сервера...');
        if (importedUrl.startsWith('http://') ||
            importedUrl.startsWith('https://')) {
          try {
            final servers = await SubscriptionService().fetch(importedUrl);
            if (servers.isNotEmpty) candidates = servers;
            _log('Импорт: серверов ${servers.length}');
          } catch (e) {
            _log('Импортированная подписка не загрузилась: $e');
            _setState(VpnState.error, 'Импортированная подписка недоступна');
            return false;
          }
          if (candidates.isEmpty) {
            _setState(
                VpnState.error, 'В импортированной подписке нет серверов');
            return false;
          }
        } else {
          candidates = [
            SubscriptionServer(
              name: 'Импортированный сервер',
              link: importedUrl,
            ),
          ];
          _log('Импорт: одиночный конфиг');
        }
      } else {
        final session = await AuthApi().getSession();
        if (session == null || !session.loggedIn || session.keys.isEmpty) {
          _setState(VpnState.error, 'Войдите в личный кабинет и купите ключ');
          return false;
        }

        final key = session.keys.firstWhere(
          (k) => k.isActive,
          orElse: () => session.keys.first,
        );

        // 2. Серверы: подписка по sub_url (как в Android), fallback — inbounds API
        _setState(VpnState.connecting, 'Получение сервера...');
        _server = key.serverName ?? '';

        final subUrl = key.subUrl;
        if (subUrl != null && subUrl.isNotEmpty) {
          try {
            final servers = await SubscriptionService().fetch(subUrl);
            if (servers.isNotEmpty) candidates = servers;
            _log('Подписка: серверов ${servers.length}');
          } catch (e) {
            _log('Подписка не загрузилась ($e), пробую inbounds API');
          }
        }

        if (candidates.isEmpty) {
          final inbounds = await KeysApi().getKeyInbounds(key.keyId);
          if (inbounds.isNotEmpty) {
            final selected = SettingsService().selectedServerName;
            final inbound = (selected != null && selected.isNotEmpty)
                ? inbounds.firstWhere(
                    (i) => i.remark == selected,
                    orElse: () => inbounds.first,
                  )
                : inbounds.first;
            final link = inbound.link ?? inbound.config ?? '';
            if (link.isNotEmpty) {
              candidates = [
                SubscriptionServer(
                  name: inbound.remark ?? key.serverName ?? '',
                  link: link,
                ),
              ];
            }
          }
        }
      }

      if (candidates.isEmpty) {
        _setState(VpnState.error, 'Нет доступных серверов');
        return false;
      }

      // 3. sing-box.exe + wintun.dll
      final exePath = findSingBoxExe();
      if (exePath == null) {
        _setState(VpnState.error,
            'sing-box.exe не найден.\nПереустановите приложение.');
        return false;
      }
      _log('sing-box: $exePath');

      final wintunPath = p.join(p.dirname(exePath), 'wintun.dll');
      if (!File(wintunPath).existsSync()) {
        _log('ERROR: wintun.dll не найден: $wintunPath');
        _setState(VpnState.error,
            'wintun.dll не найден.\nПереустановите приложение.');
        return false;
      }

      // 4. Перебираем серверы: сначала выбранный/первый, затем запасные.
      // Мёртвая нода не должна оставлять TUN поднятым без трафика.
      final ordered = rankServers(
        candidates,
        SettingsService().selectedServerName,
      );
      final attempts = ordered.length < _maxConnectAttempts
          ? ordered.length
          : _maxConnectAttempts;
      final mode = SettingsService().routingMode;
      final split = SplitTunnelService();
      final splitExclude = split.mode == SplitTunnelMode.exclude
          ? split.processes
          : const <String>[];
      final blockDomains = AdBlockService().activeDomains();
      var lastError = '';

      for (var index = 0; index < attempts; index++) {
        // Пользователь мог отключиться/закрыть приложение во время перебора.
        if (_state != VpnState.connecting) return false;
        final candidate = ordered[index];
        final label = candidate.name.trim().isNotEmpty
            ? candidate.name.trim()
            : 'Сервер ${index + 1}';
        _server = label;
        _setState(
          VpnState.connecting,
          attempts > 1
              ? 'Сервер ${index + 1}/$attempts: $label'
              : 'Запуск VPN...',
        );
        _log('Попытка ${index + 1}/$attempts: «$label»');

        final config = ConfigGenerator.generate(
          link: candidate.link,
          mode: mode,
          splitExclude: splitExclude,
          blockDomains: blockDomains,
        );
        if (config == null) {
          _log('ERROR: неподдерживаемый формат ссылки: '
              '${_maskLink(candidate.link)}');
          lastError = 'неподдерживаемый конфиг сервера';
          continue;
        }

        final configPath = await _writeConfig(config);
        _log('Config: $configPath (режим: ${mode.title})');

        // 5. Валидация конфига до запуска
        final check = await Process.run(exePath, ['check', '-c', configPath],
            workingDirectory: p.dirname(exePath));
        if (check.exitCode != 0) {
          final err = '${check.stdout}${check.stderr}'.trim();
          _log('sing-box check FAILED: $err');
          lastError = 'конфиг не прошёл проверку';
          continue;
        }
        _log('sing-box check: OK');

        // 6. Запуск и проверка, что через туннель реально идёт трафик.
        final started = await _startProcess(exePath, configPath);
        if (!started) {
          lastError = 'ядро не запустилось';
          await _stopProcess();
          if (_state != VpnState.connecting) return false;
          continue;
        }

        _setState(VpnState.connecting, 'Проверка соединения…');
        final works = await _probeTunnel();
        // Ядро могло умереть уже во время проверки: тогда TUN исчез, а прямой
        // запрос прошёл бы мимо VPN. Такой «успех» не должен становиться
        // статусом «подключено».
        if (!works || _process == null) {
          _log('Сервер «$label» не пропускает трафик — пробую следующий');
          lastError = 'сервер не пропускает трафик';
          await _stopProcess();
          if (_state != VpnState.connecting) return false;
          continue;
        }

        _connectedAt = DateTime.now();
        _setState(VpnState.connected, 'VPN подключён');
        _startStats();
        return true;
      }

      await _stopProcess();
      final detail = lastError.isEmpty ? '' : ' ($lastError)';
      _setState(
        VpnState.error,
        'Не удалось подключиться ни к одному серверу$detail',
      );
      return false;
    } catch (e, st) {
      await _stopProcess();
      _log('ERROR: $e\n$st');
      _setState(VpnState.error, 'Ошибка: $e');
      return false;
    }
  }

  Future<void> disconnect() async {
    if (_state == VpnState.disconnected) return;
    _setState(VpnState.disconnecting, 'Отключение...');
    await _stopProcess();
    _stopStats();
    _connectedAt = null;
    _server = '';
    _setState(VpnState.disconnected, 'Отключено');
  }

  /// Восстанавливает соединение, если ядро умерло или туннель перестал
  /// пропускать трафик. Ручное отключение прерывает цикл на любом шаге.
  Future<void> _autoReconnect(String reason) async {
    if (_autoReconnecting) return;
    _autoReconnecting = true;
    _log('Автопереподключение: $reason');
    try {
      await _stopProcess();
      _stopStats();
      for (var attempt = 1; attempt <= _maxAutoReconnectAttempts; attempt++) {
        if (_state == VpnState.disconnecting ||
            _state == VpnState.disconnected) {
          return;
        }
        if (attempt > 1) {
          // Даём сети/серверу прийти в себя, но не держим пользователя
          // в неведении: статус «Переподключение» виден в UI.
          _log('Автопереподключение: пауза перед попыткой $attempt');
          await Future.delayed(Duration(seconds: attempt == 2 ? 2 : 5));
          if (_state == VpnState.disconnecting ||
              _state == VpnState.disconnected) {
            return;
          }
        }
        _log(
            'Автопереподключение: попытка $attempt/$_maxAutoReconnectAttempts');
        final ok = await connect(reconnect: true);
        if (ok) {
          _log('Автопереподключение: успешно');
          return;
        }
        if (_state == VpnState.disconnecting ||
            _state == VpnState.disconnected) {
          return;
        }
      }
      _setState(
        VpnState.error,
        'Не удалось восстановить подключение. Нажмите «Подключить».',
      );
    } finally {
      _autoReconnecting = false;
    }
  }

  /// Переподключение с новым режимом маршрутизации.
  Future<bool> reconnectWithMode(RoutingMode mode) async {
    await SettingsService().setRoutingMode(mode);
    if (!isConnected) return false;
    await disconnect();
    return connect();
  }

  // ==================== ПРОЦЕСС ====================

  Future<bool> _startProcess(String exePath, String configPath) async {
    await _stopProcess();
    // Убиваем осиротевший sing-box (после force-kill приложения) и ждём,
    // пока wintun освободит TUN-адаптер, иначе «file already exists».
    await _killOrphanedSingBox();
    await _waitTunReleased();

    final ready = Completer<bool>();
    _readyCompleter = ready;
    try {
      final process = await Process.start(
        exePath,
        ['run', '-c', configPath, '--disable-color'],
        workingDirectory: p.dirname(exePath),
      );
      _process = process;

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_logSingBox);
      // sing-box пишет весь журнал (включая INFO) в stderr —
      // уровень определяется по содержимому строки, а не по потоку.
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_logSingBox);

      // Если ядро упало ещё на загрузке правил — сразу выходим и не считаем
      // подключение успешным (раньше через 4 с показывали «подключено»).
      unawaited(
        process.exitCode.then((code) {
          if (!ready.isCompleted) ready.complete(false);
        }),
      );

      final started = await ready.future.timeout(
        _startTimeout,
        onTimeout: () => false,
      );
      if (!started) {
        if (_process == process) {
          _log('sing-box не сообщил о запуске за ${_startTimeout.inSeconds} с');
        }
        await _stopProcess();
        return false;
      }

      _log('sing-box запущен');
      _readyCompleter = null;
      _watchProcess(process);
      return true;
    } catch (e) {
      _readyCompleter = null;
      _log('Не удалось запустить sing-box: $e');
      await _stopProcess();
      return false;
    }
  }

  /// Проверяет, что через поднятый TUN действительно проходит HTTPS-запрос
  /// (DNS + прокси + выход в интернет), а не просто открыт TCP-порт сервера.
  Future<bool> _probeTunnel({
    bool quiet = false,
    Duration timeout = const Duration(seconds: 7),
  }) async {
    const urls = [
      'https://www.gstatic.com/generate_204',
      'https://api.ipify.org',
    ];
    for (final url in urls) {
      final client = HttpClient()
        ..connectionTimeout = timeout
        ..idleTimeout = const Duration(seconds: 4);
      try {
        final request = await client.getUrl(Uri.parse(url)).timeout(timeout);
        final response = await request.close().timeout(timeout);
        await response.drain<void>().timeout(timeout);
        if (response.statusCode >= 200 && response.statusCode < 400) {
          if (!quiet) _log('Проверка соединения: OK (${response.statusCode})');
          return true;
        }
        if (!quiet) _log('Проверка $url: HTTP ${response.statusCode}');
      } catch (e) {
        if (!quiet) _log('Проверка $url не прошла: $e');
      } finally {
        client.close(force: true);
      }
    }
    return false;
  }

  /// Ядро может умереть и позже старта: без мониторинга UI навсегда остался бы
  /// «подключённым» с нулевой статистикой, а Kill Switch продолжал бы блокировать сеть.
  void _watchProcess(Process proc) {
    proc.exitCode.then((code) {
      if (_process != proc) return; // штатная остановка уже обнулила _process
      _process = null;
      _stopStats();
      _log('sing-box неожиданно завершился, код $code');
      if (_state == VpnState.connected) {
        // Не оставляем пользователя с «подключено» без ядра и без трафика.
        unawaited(_autoReconnect('ядро остановилось (код $code)'));
      } else {
        _setState(VpnState.error,
            'VPN-ядро остановилось (код $code). Переподключитесь.');
      }
    });
  }

  Future<void> _stopProcess() async {
    final proc = _process;
    _process = null;
    final ready = _readyCompleter;
    _readyCompleter = null;
    if (ready != null && !ready.isCompleted) ready.complete(false);
    if (proc != null) {
      _log('Остановка sing-box (pid ${proc.pid})...');
      try {
        await Process.run('taskkill', ['/PID', '${proc.pid}', '/T', '/F']);
      } catch (_) {
        try {
          proc.kill(ProcessSignal.sigterm);
        } catch (_) {}
      }
      await _waitTunReleased();
    }
  }

  /// Убивает только свой осиротевший sing-box: taskkill /IM убил бы и чужие VPN.
  Future<void> _killOrphanedSingBox() async {
    try {
      final own = findSingBoxExe();
      if (own == null) return;
      final path = own.replaceAll("'", "''");
      final cmd =
          "Get-CimInstance Win32_Process -Filter \"Name='sing-box.exe'\" | "
          "Where-Object { \$_.ExecutablePath -eq '$path' } | "
          "ForEach-Object { Stop-Process -Id \$_.ProcessId -Force }";
      final r =
          await Process.run('powershell', ['-NoProfile', '-Command', cmd]);
      if (r.exitCode == 0) _log('Осиротевший sing-box остановлен');
    } catch (_) {}
  }

  /// Ждёт, пока wintun удалит TUN-адаптер после смерти процесса (до 4 с).
  Future<void> _waitTunReleased() async {
    for (var i = 0; i < 8; i++) {
      if (!await _tunExists()) return;
      await Future.delayed(const Duration(milliseconds: 500));
    }
    _log('TUN-адаптер $_tunName всё ещё занят предыдущим процессом');
  }

  Future<bool> _tunExists() async {
    try {
      final r = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        "if (Get-NetAdapter -Name '$_tunName' -ErrorAction SilentlyContinue) { 'yes' } else { 'no' }",
      ]);
      return '${r.stdout}'.trim() == 'yes';
    } catch (_) {
      return false;
    }
  }

  // ==================== СТАТИСТИКА ====================

  void _startStats() {
    _lastRecvBytes = 0;
    _lastSentBytes = 0;
    _lastStatsAt = null;
    _pingMs = null;
    _downMbps = 0;
    _upMbps = 0;

    _statsTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _pollStats());
    _pingTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollPing());
    _healthTimer?.cancel();
    _healthTimer = Timer.periodic(_healthInterval, (_) => _checkHealth());
    _healthFailures = 0;
    _healthChecking = false;
    _pollStats();
    _pollPing();
  }

  void _stopStats() {
    _sessionId++;
    _statsTimer?.cancel();
    _statsTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _healthTimer?.cancel();
    _healthTimer = null;
    _healthFailures = 0;
    _healthChecking = false;
    _downMbps = 0;
    _upMbps = 0;
    _pingMs = null;
  }

  /// Живость уже поднятого туннеля: счётчик байт может не меняться, если
  /// пользователь ничего не качает, поэтому проверяем реальный HTTPS-запрос.
  Future<void> _checkHealth() async {
    if (_healthChecking || _autoReconnecting || !isConnected) return;
    _healthChecking = true;
    final session = _sessionId;
    try {
      final ok = await _probeTunnel(
        quiet: true,
        timeout: const Duration(seconds: 4),
      );
      if (!isConnected || _autoReconnecting || session != _sessionId) return;
      if (ok) {
        _healthFailures = 0;
        return;
      }
      _healthFailures++;
      _log(
          'Проверка туннеля не прошла ($_healthFailures/$_healthFailureLimit)');
      if (_healthFailures >= _healthFailureLimit) {
        _healthFailures = 0;
        _log('Туннель не отвечает — переподключаюсь');
        _stopStats();
        unawaited(_autoReconnect('туннель не пропускает трафик'));
      }
    } finally {
      _healthChecking = false;
    }
  }

  /// Реальные счётчики трафика TUN-адаптера через Get-NetAdapterStatistics.
  Future<void> _pollStats() async {
    if (!isConnected) return;
    try {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        "\$s = Get-NetAdapterStatistics -Name '$_tunName' -ErrorAction SilentlyContinue | Select-Object -First 1; "
            "if (\$s) { Write-Output ('{0} {1}' -f \$s.ReceivedBytes, \$s.SentBytes) }",
      ]);
      final out = '${result.stdout}'.trim();
      final parts = out.split(RegExp(r'\s+'));
      if (parts.length != 2) return;
      final recv = int.tryParse(parts[0]);
      final sent = int.tryParse(parts[1]);
      if (recv == null || sent == null) return;

      final now = DateTime.now();
      final prevAt = _lastStatsAt;
      if (prevAt != null) {
        final dt = now.difference(prevAt).inMilliseconds / 1000.0;
        if (dt > 0.1) {
          _downMbps = (recv - _lastRecvBytes) * 8 / dt / 1e6;
          _upMbps = (sent - _lastSentBytes) * 8 / dt / 1e6;
          if (_downMbps < 0) _downMbps = 0;
          if (_upMbps < 0) _upMbps = 0;
        }
      }
      _lastRecvBytes = recv;
      _lastSentBytes = sent;
      _lastStatsAt = now;
      _emit();
    } catch (e) {
      debugPrint('Stats poll error: $e');
    }
  }

  /// Пинг через TUN (ICMP к 1.1.1.1).
  Future<void> _pollPing() async {
    if (!isConnected) return;
    try {
      final result =
          await Process.run('ping', ['-n', '1', '-w', '2000', '1.1.1.1']);
      final out = '${result.stdout}';
      final m = RegExp(r'(?:time|время)[=<](\d+)', caseSensitive: false)
          .firstMatch(out);
      _pingMs = m != null ? int.tryParse(m.group(1)!) : null;
      _emit();
    } catch (_) {
      _pingMs = null;
    }
  }

  // ==================== КОНФИГ ====================

  Future<String> _writeConfig(Map<String, dynamic> config) async {
    final appDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(appDir.path, 'sing-box'));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final configPath = p.join(dir.path, 'config.json');
    await File(configPath).writeAsString(
      const JsonEncoder.withIndent('  ').convert(config),
    );
    return configPath;
  }

  /// Общий поиск ядра: используется и VpnService, и Kill Switch.
  static String? findSingBoxExe() {
    // 1. Рядом с .exe приложения (установщик кладёт туда же)
    try {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final candidate = p.join(exeDir, 'sing-box.exe');
      if (File(candidate).existsSync()) return candidate;
      // 2. Подкаталог sing-box (портативная раскладка)
      final sub = p.join(exeDir, 'sing-box', 'sing-box.exe');
      if (File(sub).existsSync()) return sub;
    } catch (_) {}
    // 3. Текущая директория (разработка: flutter run)
    final local = p.join(Directory.current.path, 'sing-box.exe');
    if (File(local).existsSync()) return local;
    final localSub = p.join(Directory.current.path, 'sing-box', 'sing-box.exe');
    if (File(localSub).existsSync()) return localSub;
    return null;
  }

  // ==================== HELPERS ====================

  Future<bool> _isAdministrator() async {
    if (!Platform.isWindows) return true;
    try {
      final result = await Process.run('net', ['session']);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  void _setState(VpnState state, String message, {bool reconnecting = false}) {
    _state = state;
    _message = message;
    if (reconnecting) _reconnecting = true;
    if (state == VpnState.connected ||
        state == VpnState.disconnected ||
        state == VpnState.error) {
      _reconnecting = false;
    }
    if (state != VpnState.connected) _log('STATE: $state — $message');
    _emit();
  }

  void _emit() {
    if (!_statusController.isClosed) {
      _statusController.add(currentStatus);
    }
  }

  void _log(String msg) {
    final line = '${DateTime.now().toIso8601String().substring(11, 19)} $msg';
    _logLines.add(line);
    if (_logLines.length > _maxLogLines) {
      _logLines.removeRange(0, _logLines.length - _maxLogLines);
    }
    debugPrint('[VPN] $msg');
  }

  /// Помечает строку журнала sing-box по её уровню, а не по потоку вывода.
  void _logSingBox(String line) {
    if (line.contains('sing-box started')) {
      final ready = _readyCompleter;
      if (ready != null && !ready.isCompleted) ready.complete(true);
    }
    if (line.contains('ERROR') || line.contains('FATAL')) {
      _log('[sing-box ERR] $line');
    } else if (line.contains('WARN')) {
      _log('[sing-box WARN] $line');
    } else {
      _log('[sing-box] $line');
    }
  }

  String _maskLink(String link) {
    if (link.length < 24) return link;
    return '${link.substring(0, 12)}...${link.substring(link.length - 8)}';
  }

  void dispose() {
    _stopStats();
    _statusController.close();
  }
}
