import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/motion/app_motion.dart';
import '../../../core/services/config_generator.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/services/vpn_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/eclipse_decoration.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/eclipse_logo.dart';
import '../../modes/presentation/modes_screen.dart';
import 'widgets/power_button.dart';
import 'widgets/stats_card.dart';

/// Главный экран — как в Android-приложении:
/// шапка с логотипом и профилем, кнопка питания, карточки статуса,
/// сервера и маршрутизации, три карточки статистики.
class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenAccount;

  const HomeScreen({super.key, required this.onOpenAccount});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _vpn = VpnService();
  StreamSubscription<VpnStatus>? _vpnSub;
  Timer? _uptimeTimer;

  VpnStatus _status = const VpnStatus(state: VpnState.disconnected);
  bool _showLogs = false;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _vpnSub = _vpn.statusStream.listen((status) {
      if (!mounted) return;
      setState(() => _status = status);
      if (status.isConnected) {
        if (!_pulseController.isAnimating) _pulseController.repeat();
      } else if (!status.isConnecting) {
        _pulseController.stop();
        _pulseController.reset();
      }
    });

    _uptimeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _status.isConnected) setState(() {});
    });
  }

  @override
  void dispose() {
    _vpnSub?.cancel();
    _uptimeTimer?.cancel();
    _pulseController.dispose();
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

  void _openModes() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ModesScreen()),
    );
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final powerSize =
            (constraints.maxHeight - 390).clamp(232.0, 300.0).toDouble();
        return Container(
          color: Colors.transparent,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  EclipseReveal(
                    offset: const Offset(0, 10),
                    child: _buildHeader(),
                  ),
                  const SizedBox(height: 4),
                  EclipseReveal(
                    delay: const Duration(milliseconds: 40),
                    offset: const Offset(0, 14),
                    child: PowerButton(
                      isConnected: _status.isConnected,
                      isConnecting: _status.isConnecting,
                      onTap: _toggleConnection,
                      pulseController: _pulseController,
                      uptime: _status.uptime,
                      size: powerSize,
                    ),
                  ),
                  const SizedBox(height: 16),
                  EclipseReveal(
                    delay: const Duration(milliseconds: 90),
                    child:
                        _StatusCard(status: _status, onTap: _toggleConnection),
                  ),
                  const SizedBox(height: 12),
                  EclipseReveal(
                    delay: const Duration(milliseconds: 130),
                    child: _ServerCard(
                      serverName: _status.server.isNotEmpty
                          ? _status.server
                          : 'Автоподбор сервера',
                    ),
                  ),
                  const SizedBox(height: 12),
                  EclipseReveal(
                    delay: const Duration(milliseconds: 170),
                    child: _RoutingCard(mode: mode.title, onTap: _openModes),
                  ),
                  const SizedBox(height: 14),
                  EclipseReveal(
                    delay: const Duration(milliseconds: 210),
                    child: Row(
                      children: [
                        Expanded(
                          child: StatsCard(
                            icon: Icons.arrow_downward,
                            iconColor: AppTheme.successGreen,
                            value: _status.isConnected
                                ? (_status.downloadMbps / 8).toStringAsFixed(1)
                                : '0.0',
                            label: 'МБ/с',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: StatsCard(
                            icon: Icons.arrow_upward,
                            iconColor: AppTheme.errorRed,
                            value: _status.isConnected
                                ? (_status.uploadMbps / 8).toStringAsFixed(1)
                                : '0.0',
                            label: 'МБ/с',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: StatsCard(
                            topLabel: 'Ping',
                            value: _status.pingMs?.toString() ?? '--',
                            label: 'мс',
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
                                color: AppTheme.errorRed.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color:
                                      AppTheme.errorRed.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                _status.message,
                                style: TextStyle(
                                    color: AppTheme.errorRed, fontSize: 13),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-error')),
                  ),
                  EclipseFadeSize(
                    child: hasLogs
                        ? Padding(
                            key: const ValueKey('logs-toggle'),
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                EclipsePressable(
                                  onTap: () =>
                                      setState(() => _showLogs = !_showLogs),
                                  hoverScale: 1.04,
                                  pressedScale: 0.95,
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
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
                                              fontSize: 12,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        AnimatedRotation(
                                          turns: _showLogs ? 0.5 : 0,
                                          duration: EclipseMotion.standard,
                                          curve: EclipseMotion.standardCurve,
                                          child: Icon(
                                            Icons.expand_more,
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
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      'Копировать',
                                      style: TextStyle(
                                        fontSize: 12,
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
                            height: 180,
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.cardDark,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: SingleChildScrollView(
                              reverse: true,
                              child: Text(
                                _vpn.logs,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.textMuted,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-logs-panel')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _avatarImage(String? base64) {
    if (base64 != null && base64.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(base64),
          fit: BoxFit.cover,
          width: 44,
          height: 44,
          errorBuilder: (_, __, ___) => _avatarFallback(),
        );
      } catch (_) {}
    }
    return _avatarFallback();
  }

  Widget _avatarFallback() => Icon(
        Icons.person,
        color: AppTheme.goldAccent,
        size: 24,
      );

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          const EclipseLogoSmall(),
          const SizedBox(width: 10),
          const EclipseWordmark(),
          const Spacer(),
          ValueListenableBuilder<String?>(
            valueListenable: SessionService.avatarBase64,
            builder: (context, avatar, _) {
              return Tooltip(
                message: 'Аккаунт и настройки',
                child: EclipsePressable(
                  onTap: widget.onOpenAccount,
                  hoverScale: 1.08,
                  pressedScale: 0.94,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: AppTheme.goldAccent, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppTheme.goldAccent.withValues(alpha: 0.22),
                              blurRadius: 8,
                              spreadRadius: 0,
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _avatarImage(avatar),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppTheme.goldAccent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 3,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.settings,
                            size: 12,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ==================== КАРТОЧКИ ====================

/// Однострочный текст с мягкой сменой значения (сервер, режим, статус).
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
            begin: const Offset(0, 0.18),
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
  final VoidCallback onTap;

  const _StatusCard({required this.status, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final connected = status.isConnected;
    final label = status.isConnecting
        ? (connected ? 'Отключение...' : 'Подключение...')
        : (connected
            ? 'VPN подключён'
            : (status.state == VpnState.error ? 'Ошибка' : 'VPN отключён'));
    final subtitle =
        connected ? 'Трафик зашифрован' : 'Нажмите кнопку для подключения';
    return _BaseCard(
      onTap: onTap,
      highlighted: connected,
      child: Row(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: AnimatedSwitcher(
              duration: EclipseMotion.standard,
              switchInCurve: EclipseMotion.entrance,
              switchOutCurve: EclipseMotion.exit,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: status.isConnecting
                  ? SizedBox(
                      key: const ValueKey('spinner'),
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.goldAccent,
                      ),
                    )
                  : Icon(
                      Icons.lock,
                      key: ValueKey(connected ? 'connected' : 'off'),
                      color: connected
                          ? AppTheme.successGreen
                          : AppTheme.textMuted,
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AnimatedLine(
                  text: label,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color:
                        connected ? AppTheme.goldAccent : AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                _AnimatedLine(
                  text: subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  final String serverName;

  const _ServerCard({required this.serverName});

  @override
  Widget build(BuildContext context) {
    return _BaseCard(
      onTap: () {},
      child: Row(
        children: [
          Expanded(
            child: _AnimatedLine(
              text: serverName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          Icon(Icons.bolt, color: AppTheme.goldAccent, size: 24),
        ],
      ),
    );
  }
}

class _RoutingCard extends StatelessWidget {
  final String mode;
  final VoidCallback onTap;

  const _RoutingCard({required this.mode, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _BaseCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: _AnimatedLine(
              text: 'Маршрутизация: $mode',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          Icon(Icons.chevron_right, color: AppTheme.textSecondary, size: 22),
        ],
      ),
    );
  }
}

/// Карточка с мягким hover-подъёмом, нажатием и подсветкой активного
/// состояния. Граница и масштаб меняются плавно, без резких скачков.
class _BaseCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool highlighted;

  const _BaseCard({
    required this.child,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  State<_BaseCard> createState() => _BaseCardState();
}

class _BaseCardState extends State<_BaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.highlighted || _hovered;
    return EclipsePressable(
      onTap: widget.onTap,
      onHoverChanged: (value) {
        if (mounted) setState(() => _hovered = value);
      },
      child: AnimatedContainer(
        duration: EclipseMotion.standard,
        curve: EclipseMotion.standardCurve,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: EclipseDecoration.surface(
          border: accent
              ? AppTheme.goldAccent.withValues(alpha: _hovered ? 0.42 : 0.3)
              : AppTheme.cardBorder,
        ),
        child: widget.child,
      ),
    );
  }
}
