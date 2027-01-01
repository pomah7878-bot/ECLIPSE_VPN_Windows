import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/motion/app_motion.dart';
import '../../../core/services/config_generator.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/services/vpn_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/eclipse_decoration.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/eclipse_logo.dart';
import '../../../core/widgets/eclipse_tile.dart';
import '../../modes/presentation/modes_screen.dart';
import 'widgets/home_backdrop.dart';
import 'widgets/power_button.dart';
import 'widgets/stats_card.dart';

/// Главный экран ECLIPSE Unlimited в стиле PREMIUM DARK TECHNOLOGY.
///
/// Вся логика подключения, статистики, маршрутизации и выбора сервера
/// остаётся прежней; меняется только визуальная подача и анимации.
class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenAccount;
  final VoidCallback? onOpenSettings;
  final VpnStatus? initialStatus;

  const HomeScreen({
    super.key,
    required this.onOpenAccount,
    this.onOpenSettings,
    this.initialStatus,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final _vpn = VpnService();
  StreamSubscription<VpnStatus>? _vpnSub;
  Timer? _uptimeTimer;

  VpnStatus _status = const VpnStatus(state: VpnState.disconnected);
  bool _showLogs = false;
  bool _reconnecting = false;

  late AnimationController _pulseController;
  late AnimationController _ambientController;

  final List<double> _downHistory = [];
  final List<double> _upHistory = [];
  final List<double> _pingHistory = [];

  @override
  void initState() {
    super.initState();
    _status =
        widget.initialStatus ?? const VpnStatus(state: VpnState.disconnected);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (!WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      _ambientController.repeat();
    }
    _vpnSub = _vpn.statusStream.listen(_onStatus);
    if (_status.isConnected) {
      _pulseController.repeat();
      _pushSample(_downHistory, _status.downloadMbps / 8);
      _pushSample(_upHistory, _status.uploadMbps / 8);
      final ping = _status.pingMs;
      if (ping != null) _pushSample(_pingHistory, ping.toDouble());
    }
    _uptimeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _status.isConnected) setState(() {});
    });
  }

  void _pushSample(List<double> target, double value) {
    if (!value.isFinite || value < 0) return;
    target.add(value);
    if (target.length > 24) target.removeAt(0);
  }

  void _onStatus(VpnStatus status) {
    if (!mounted) return;
    setState(() {
      _status = status;
      if (status.state == VpnState.connecting && status.reconnecting) {
        _reconnecting = true;
      }
      if (status.state == VpnState.connected ||
          status.state == VpnState.disconnected ||
          status.state == VpnState.error) {
        _reconnecting = false;
      }
      if (status.isConnected) {
        _pushSample(_downHistory, status.downloadMbps / 8);
        _pushSample(_upHistory, status.uploadMbps / 8);
        final ping = status.pingMs;
        if (ping != null) _pushSample(_pingHistory, ping.toDouble());
      } else if (status.state == VpnState.disconnected) {
        _downHistory.clear();
        _upHistory.clear();
        _pingHistory.clear();
      }
    });
    if (status.isConnected) {
      if (!_pulseController.isAnimating) _pulseController.repeat();
    } else if (!status.isConnecting) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _vpnSub?.cancel();
    _uptimeTimer?.cancel();
    _pulseController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  Future<void> _toggleConnection() async {
    if (_vpn.isBusy) return;
    if (_vpn.isConnected) {
      await _vpn.disconnect();
    } else {
      setState(() => _showLogs = false);
      final ok = await _vpn.connect();
      if (!ok && mounted) setState(() => _showLogs = true);
    }
  }

  String get _powerLabel {
    switch (_status.state) {
      case VpnState.connecting:
        return _reconnecting ? 'ПЕРЕПОДКЛЮЧЕНИЕ' : 'ПОДКЛЮЧЕНИЕ';
      case VpnState.disconnecting:
        return 'ОТКЛЮЧЕНИЕ';
      case VpnState.error:
        return 'ПОВТОРИТЬ';
      case VpnState.connected:
      case VpnState.disconnected:
        return 'ПОДКЛЮЧИТЬ';
    }
  }

  int get _signalQuality {
    if (!_status.isConnected) return 0;
    final ping = _status.pingMs;
    if (ping == null) return 3;
    if (ping <= 60) return 4;
    if (ping <= 120) return 3;
    if (ping <= 250) return 2;
    return 1;
  }

  Future<void> _openModes() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ModesScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openServerPicker() async {
    if (_vpn.isBusy) return;
    final choice = await showEclipseDialog<_ServerChoice>(
      context: context,
      builder: (_) => _ServerPickerDialog(
        loadServers: () => _vpn.availableServerNames(),
        selectedName: SettingsService().selectedServerName,
        connectedName: _status.isConnected && _status.server.isNotEmpty
            ? _status.server
            : null,
      ),
    );
    if (choice == null || !mounted) return;
    await SettingsService().setSelectedServerName(choice.name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          choice.name == null
              ? 'Включён автоподбор сервера'
              : 'Выбран сервер: ${choice.name}',
        ),
      ),
    );
    if (_vpn.isConnected) {
      await _vpn.disconnect();
      if (mounted) await _vpn.connect();
    } else if (mounted) {
      setState(() {});
    }
  }

  void _copyLogs() {
    Clipboard.setData(ClipboardData(text: _vpn.logs));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Логи скопированы'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = SettingsService().routingMode;
    final hasError = _status.state == VpnState.error;
    final hasLogs = _vpn.logs.isNotEmpty;
    final selectedServer = SettingsService().selectedServerName;
    final connected = _status.isConnected;

    return LayoutBuilder(
      builder: (context, constraints) {
        final powerSize =
            (constraints.maxHeight - 420).clamp(220.0, 320.0).toDouble();
        const headerHeight = 44.0;
        const topPadding = 8.0;
        const powerTop = topPadding + headerHeight + 4;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: HomeCosmicBackdrop(
                powerTop: powerTop,
                powerSize: powerSize,
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EclipseReveal(
                          offset: const Offset(0, 10),
                          child: _buildHeader(),
                        ),
                        const SizedBox(height: 4),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 40),
                          offset: const Offset(0, 16),
                          child: Center(
                            child: PowerButton(
                              isConnected: connected,
                              isConnecting: _status.isConnecting,
                              onTap: _toggleConnection,
                              pulseController: _pulseController,
                              ambientController: _ambientController,
                              uptime: _status.uptime,
                              size: powerSize,
                              label: connected ? null : _powerLabel,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 90),
                          child: _StatusCard(
                            status: _status,
                            reconnecting: _reconnecting,
                            onTap: _toggleConnection,
                          ),
                        ),
                        const SizedBox(height: 10),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 130),
                          child: _ServerCard(
                            title: connected && _status.server.isNotEmpty
                                ? _status.server
                                : (selectedServer ?? 'Автоподбор сервера'),
                            subtitle: connected
                                ? (selectedServer == null
                                    ? 'Автоподбор · активное подключение'
                                    : 'Выбранный сервер')
                                : (selectedServer == null
                                    ? 'Первый рабочий сервер подписки'
                                    : 'Сервер выбран вручную'),
                            quality: _signalQuality,
                            onTap: _openServerPicker,
                          ),
                        ),
                        const SizedBox(height: 10),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 170),
                          child: _RoutingCard(
                            modeTitle: mode.title,
                            onTap: _openModes,
                          ),
                        ),
                        const SizedBox(height: 12),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 210),
                          child: Row(
                            children: [
                              Expanded(
                                child: StatsCard(
                                  icon: Icons.arrow_downward_rounded,
                                  accent: AppTheme.successGreen,
                                  title: 'Приём',
                                  value:
                                      connected ? _status.downloadMbps / 8 : 0,
                                  unit: 'МБ/с',
                                  history: _downHistory,
                                  active: connected,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: StatsCard(
                                  icon: Icons.arrow_upward_rounded,
                                  accent: const Color(0xFFE0786A),
                                  title: 'Отдача',
                                  value: connected ? _status.uploadMbps / 8 : 0,
                                  unit: 'МБ/с',
                                  history: _upHistory,
                                  active: connected,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: StatsCard(
                                  icon: Icons.network_ping_rounded,
                                  accent: AppTheme.goldAccent,
                                  title: 'Ping',
                                  value: connected
                                      ? _status.pingMs?.toDouble()
                                      : null,
                                  unit: 'мс',
                                  decimals: 0,
                                  history: _pingHistory,
                                  active: connected && _status.pingMs != null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        EclipseFadeSize(
                          child: hasError
                              ? Padding(
                                  key: const ValueKey('connection-error'),
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.errorRed
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: AppTheme.errorRed
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.error_outline_rounded,
                                            color: AppTheme.errorRed, size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _status.message,
                                            style: TextStyle(
                                              color: AppTheme.errorRed,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey('no-error')),
                        ),
                        EclipseFadeSize(
                          child: hasLogs
                              ? Padding(
                                  key: const ValueKey('logs-toggle'),
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      EclipsePressable(
                                        onTap: () => setState(
                                            () => _showLogs = !_showLogs),
                                        hoverScale: 1.04,
                                        pressedScale: 0.95,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 4),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              AnimatedSwitcher(
                                                duration: EclipseMotion.fast,
                                                child: Text(
                                                  _showLogs
                                                      ? 'Скрыть логи'
                                                      : 'Показать логи',
                                                  key: ValueKey(_showLogs),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppTheme.textMuted,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              AnimatedRotation(
                                                turns: _showLogs ? 0.5 : 0,
                                                duration:
                                                    EclipseMotion.standard,
                                                curve:
                                                    EclipseMotion.standardCurve,
                                                child: Icon(
                                                  Icons.expand_more_rounded,
                                                  size: 16,
                                                  color: AppTheme.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      EclipsePressable(
                                        onTap: _copyLogs,
                                        hoverScale: 1.05,
                                        pressedScale: 0.95,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 4),
                                          child: Text(
                                            'Копировать',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.goldAccent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey('no-logs-toggle')),
                        ),
                        AnimatedSwitcher(
                          duration: EclipseMotion.standard,
                          switchInCurve: EclipseMotion.entrance,
                          switchOutCurve: EclipseMotion.exit,
                          child: _showLogs && hasLogs
                              ? Container(
                                  key: const ValueKey('logs-panel'),
                                  width: double.infinity,
                                  height: 170,
                                  margin: const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.all(12),
                                  decoration: EclipseDecoration.surface(
                                    radius: 18,
                                    color: AppTheme.cardDarkSecondary,
                                  ),
                                  child: SingleChildScrollView(
                                    reverse: true,
                                    child: Text(
                                      _vpn.logs,
                                      style: TextStyle(
                                        fontSize: 10,
                                        height: 1.4,
                                        color: AppTheme.textMuted,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey('no-logs-panel')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          AnimatedBuilder(
            animation: _ambientController,
            builder: (context, _) {
              final wave = 0.5 +
                  0.5 * math.sin(_ambientController.value * 2 * math.pi - 0.8);
              return EclipseLogoSmall(glow: 0.25 + wave * 0.75);
            },
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: EclipseWordmark(),
              ),
            ),
          ),
          ValueListenableBuilder<String?>(
            valueListenable: SessionService.avatarBase64,
            builder: (context, avatar, _) {
              return Tooltip(
                message: 'Профиль',
                child: EclipsePressable(
                  onTap: widget.onOpenAccount,
                  hoverScale: 1.08,
                  pressedScale: 0.94,
                  child: _headerAvatar(avatar),
                ),
              );
            },
          ),
          if (widget.onOpenSettings != null) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Настройки',
              child: EclipsePressable(
                onTap: widget.onOpenSettings,
                hoverScale: 1.08,
                pressedScale: 0.94,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1A2233), Color(0xFF101623)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Icon(
                    Icons.settings_outlined,
                    color: AppTheme.textSecondary,
                    size: 19,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerAvatar(String? base64) {
    Widget image;
    if (base64 != null && base64.isNotEmpty) {
      try {
        image = Image.memory(
          base64Decode(base64),
          fit: BoxFit.cover,
          width: 40,
          height: 40,
          errorBuilder: (_, __, ___) => _avatarFallback(),
        );
      } catch (_) {
        image = _avatarFallback();
      }
    } else {
      image = _avatarFallback();
    }
    return SizedBox(
      width: 42,
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.goldAccent.withValues(alpha: 0.85),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.goldAccent.withValues(alpha: 0.16),
                  blurRadius: 12,
                  spreadRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
              gradient: const RadialGradient(
                colors: [Color(0xFF243049), Color(0xFF0B111C)],
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: image,
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 17,
              height: 17,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [EclipseTokens.goldLight, EclipseTokens.gold],
                ),
                border: Border.all(color: const Color(0xFF070B12), width: 1.5),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                size: 10,
                color: EclipseTokens.onGold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarFallback() => Icon(
        Icons.person_rounded,
        color: AppTheme.goldAccent,
        size: 22,
      );
}

class _AnimatedLine extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _AnimatedLine({required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: EclipseMotion.standard,
      switchInCurve: EclipseMotion.entrance,
      switchOutCurve: EclipseMotion.exit,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.centerLeft,
        children: [
          ...previousChildren,
          if (currentChild != null) currentChild,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.16),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: Text(
        text,
        key: ValueKey(text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final VpnStatus status;
  final bool reconnecting;
  final VoidCallback onTap;

  const _StatusCard({
    required this.status,
    required this.reconnecting,
    required this.onTap,
  });

  String get _title {
    switch (status.state) {
      case VpnState.disconnected:
        return 'VPN отключён';
      case VpnState.connecting:
        return reconnecting ? 'Переподключение...' : 'Подключение...';
      case VpnState.connected:
        return 'VPN подключён';
      case VpnState.disconnecting:
        return 'Отключение...';
      case VpnState.error:
        return 'Ошибка соединения';
    }
  }

  String get _subtitle {
    switch (status.state) {
      case VpnState.disconnected:
        return 'Нажмите кнопку для подключения';
      case VpnState.connecting:
        return status.message.isNotEmpty
            ? status.message
            : 'Устанавливаем защищённое соединение';
      case VpnState.connected:
        return status.server.isNotEmpty ? status.server : 'Трафик зашифрован';
      case VpnState.disconnecting:
        return 'Завершаем защищённую сессию';
      case VpnState.error:
        return status.message.isNotEmpty
            ? status.message
            : 'Проверьте соединение и попробуйте снова';
    }
  }

  Color get _accent {
    switch (status.state) {
      case VpnState.connected:
        return AppTheme.successGreen;
      case VpnState.error:
        return AppTheme.errorRed;
      case VpnState.connecting:
      case VpnState.disconnecting:
        return AppTheme.goldAccent;
      case VpnState.disconnected:
        return AppTheme.textSecondary;
    }
  }

  IconData get _icon {
    switch (status.state) {
      case VpnState.connected:
        return Icons.shield_rounded;
      case VpnState.error:
        return Icons.gpp_maybe_rounded;
      case VpnState.connecting:
      case VpnState.disconnecting:
        return Icons.sync_rounded;
      case VpnState.disconnected:
        return Icons.shield_outlined;
    }
  }

  String _formatUptime(Duration uptime) {
    final h = uptime.inHours.toString().padLeft(2, '0');
    final m = (uptime.inMinutes % 60).toString().padLeft(2, '0');
    final s = (uptime.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent;
    final connected = status.state == VpnState.connected;
    return EclipsePressable(
      onTap: onTap,
      hoverScale: 1.012,
      pressedScale: 0.988,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            AnimatedContainer(
              duration: EclipseMotion.standard,
              curve: EclipseMotion.standardCurve,
              padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: connected ? 0.11 : 0.045),
                      AppTheme.cardDark,
                    ),
                    EclipseDecoration.shade(AppTheme.cardDark, 0.82),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: accent.withValues(alpha: connected ? 0.52 : 0.24),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.42),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                  if (connected)
                    BoxShadow(
                      color: accent.withValues(alpha: 0.10),
                      blurRadius: 26,
                      spreadRadius: -4,
                    ),
                ],
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: EclipseMotion.standard,
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent.withValues(alpha: 0.22),
                          accent.withValues(alpha: 0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: EclipseMotion.standard,
                        switchInCurve: EclipseMotion.entrance,
                        switchOutCurve: EclipseMotion.exit,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.7, end: 1)
                                .animate(animation),
                            child: child,
                          ),
                        ),
                        child: status.isConnecting
                            ? SizedBox(
                                key: const ValueKey('status-spinner'),
                                width: 21,
                                height: 21,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: accent,
                                  backgroundColor:
                                      accent.withValues(alpha: 0.16),
                                ),
                              )
                            : Icon(
                                _icon,
                                key: ValueKey(status.state),
                                color: accent,
                                size: 23,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _AnimatedLine(
                          text: _title,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.1,
                            color: status.state == VpnState.error
                                ? AppTheme.errorRed
                                : AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        _AnimatedLine(
                          text: _subtitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (connected) ...[
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatUptime(status.uptime),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'СЕССИЯ',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ] else if (status.state != VpnState.connecting) ...[
                    const SizedBox(width: 8),
                    Icon(
                      status.state == VpnState.error
                          ? Icons.error_outline_rounded
                          : Icons.chevron_right_rounded,
                      color: status.state == VpnState.error
                          ? accent
                          : AppTheme.textMuted.withValues(alpha: 0.7),
                      size: 22,
                    ),
                  ],
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _StatusSheenPainter(color: accent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Тонкая диагональная золотая лента справа в статусной карточке.
class _StatusSheenPainter extends CustomPainter {
  final Color color;

  const _StatusSheenPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final x = size.width - 26 - i * 20;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 8, 0)
        ..lineTo(x - 34, size.height)
        ..lineTo(x - 42, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              color.withValues(alpha: i == 0 ? 0.20 : 0.09),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(x - 44, 0, 54, size.height)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StatusSheenPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SignalBars extends StatelessWidget {
  final int quality;

  const _SignalBars({required this.quality});

  @override
  Widget build(BuildContext context) {
    final color = quality >= 3
        ? AppTheme.successGreen
        : (quality == 2 ? AppTheme.goldAccent : AppTheme.errorRed);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 4; i++) ...[
          Container(
            width: 3.4,
            height: 5.0 + i * 2.6,
            decoration: BoxDecoration(
              color: i < quality
                  ? color
                  : AppTheme.cardBorder.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (i != 3) const SizedBox(width: 2.4),
        ],
      ],
    );
  }
}

class _ServerCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final int quality;
  final VoidCallback onTap;

  const _ServerCard({
    required this.title,
    required this.subtitle,
    required this.quality,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return EclipseTile(
      onTap: onTap,
      leading: const EclipseIconBadge(
        icon: Icons.bolt_rounded,
        color: EclipseTokens.gold,
      ),
      title: title,
      subtitle: subtitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SignalBars(quality: quality),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: AppTheme.textMuted.withValues(alpha: 0.85),
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _RoutingCard extends StatelessWidget {
  final String modeTitle;
  final VoidCallback onTap;

  const _RoutingCard({required this.modeTitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return EclipseTile(
      onTap: onTap,
      leading: const EclipseIconBadge(
        icon: Icons.alt_route_rounded,
        color: EclipseTokens.gold,
      ),
      title: 'Маршрутизация',
      subtitle: modeTitle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.successGreen,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.successGreen.withValues(alpha: 0.55),
                  blurRadius: 7,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: AppTheme.textMuted.withValues(alpha: 0.85),
            size: 20,
          ),
        ],
      ),
    );
  }
}

/// Результат выбора в диалоге серверов: [name] == null — автоподбор.
class _ServerChoice {
  final String? name;

  const _ServerChoice(this.name);
}

class _ServerPickerDialog extends StatefulWidget {
  final Future<List<String>> Function() loadServers;
  final String? selectedName;
  final String? connectedName;

  const _ServerPickerDialog({
    required this.loadServers,
    required this.selectedName,
    required this.connectedName,
  });

  @override
  State<_ServerPickerDialog> createState() => _ServerPickerDialogState();
}

class _ServerPickerDialogState extends State<_ServerPickerDialog> {
  late Future<List<String>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loadServers();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: AppTheme.goldAccent.withValues(alpha: 0.38),
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      title: Row(
        children: [
          const EclipseIconBadge(
            icon: Icons.dns_rounded,
            color: EclipseTokens.gold,
            size: 36,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'Выбор сервера',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
      content: SizedBox(
        width: 360,
        child: FutureBuilder<List<String>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 150,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final names = snapshot.data ?? const <String>[];
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 390),
              child: ListView(
                shrinkWrap: true,
                children: [
                  _ServerOption(
                    title: 'Автоподбор сервера',
                    subtitle: 'Первый рабочий сервер подписки',
                    icon: Icons.auto_awesome_rounded,
                    selected: widget.selectedName == null,
                    current: widget.connectedName != null &&
                        widget.selectedName == null,
                    onTap: () =>
                        Navigator.pop(context, const _ServerChoice(null)),
                  ),
                  const SizedBox(height: 6),
                  if (names.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Список серверов недоступен. Проверьте подключение '
                        'к интернету и попробуйте снова.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    for (final name in names) ...[
                      _ServerOption(
                        title: name,
                        subtitle: 'Сервер подписки',
                        icon: Icons.public_rounded,
                        selected: widget.selectedName == name,
                        current: widget.connectedName == name,
                        onTap: () =>
                            Navigator.pop(context, _ServerChoice(name)),
                      ),
                      const SizedBox(height: 6),
                    ],
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}

class _ServerOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool current;
  final VoidCallback onTap;

  const _ServerOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return EclipsePressable(
      onTap: onTap,
      hoverScale: 1.01,
      pressedScale: 0.99,
      child: AnimatedContainer(
        duration: EclipseMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.goldAccent.withValues(alpha: 0.10)
              : AppTheme.cardDarkSecondary.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppTheme.goldAccent.withValues(alpha: 0.45)
                : AppTheme.cardBorder.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppTheme.goldAccent : AppTheme.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color:
                          selected ? AppTheme.goldAccent : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    current ? 'Текущее подключение' : subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle_rounded,
                color: AppTheme.goldAccent,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
