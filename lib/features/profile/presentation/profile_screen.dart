import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/api/account_api.dart';
import '../../../core/api/auth_api.dart';
import '../../../core/api/keys_api.dart';
import '../../../core/motion/app_motion.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/eclipse_decoration.dart';
import '../../../core/widgets/avatar_editor.dart';
import '../../../core/widgets/eclipse_logo.dart';
import '../../../core/widgets/eclipse_tile.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../keys/presentation/keys_screen.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../support/presentation/support_screen.dart';
import '../domain/subscription_summary.dart';
import 'widgets/subscription_card.dart';

/// Профиль клиента ECLIPSE Unlimited в стиле PREMIUM DARK TECHNOLOGY:
/// аккаунт, подписка, быстрые действия, реферальная программа, промокод,
/// история платежей и выход. Вся существующая логика и API сохранены.
class ProfileScreen extends StatefulWidget {
  /// Необязательные стартовые данные: позволяют открыть профиль сразу с
  /// готовым состоянием (предпросмотр/тесты) без сетевого запроса.
  final AccountSessionResponse? initialSession;
  final ReferralInfo? initialReferral;
  final HistoryInfo? initialHistory;
  final KeyDevicesResponse? initialDevices;

  const ProfileScreen({
    super.key,
    this.initialSession,
    this.initialReferral,
    this.initialHistory,
    this.initialDevices,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = AuthApi();
  final _account = AccountApi();
  final _keys = KeysApi();
  final _promoController = TextEditingController();

  AccountSessionResponse? _session;
  ReferralInfo? _referral;
  HistoryInfo? _history;
  KeyDevicesResponse? _devices;
  bool _loading = true;
  String? _error;
  String? _promoMessage;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSession;
    if (initial != null) {
      _session = initial;
      _referral = widget.initialReferral;
      _history = widget.initialHistory;
      _devices = widget.initialDevices;
      _loading = false;
      SessionService.avatarBase64.value = initial.avatarBase64;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await _auth.getSession();
      if (session == null || !session.loggedIn) {
        SessionService.setLoggedIn(false);
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        return;
      }
      ReferralInfo? referral;
      HistoryInfo? history;
      try {
        referral = await _account.getReferral();
      } catch (_) {}
      try {
        history = await _account.getHistory();
      } catch (_) {}
      // Устройства текущего ключа — только для счётчика в карточке подписки;
      // без них карточка просто не показывает полосу устройств.
      KeyDevicesResponse? devices;
      final currentKey =
          SubscriptionSummary.currentKey(session.keys, DateTime.now());
      if (currentKey != null) {
        try {
          devices = await _keys.getKeyDevices(currentKey.keyId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _session = session;
        SessionService.avatarBase64.value = session.avatarBase64;
        _referral = referral;
        _history = history;
        _devices = devices;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось загрузить профиль';
        _loading = false;
      });
    }
  }

  Future<void> _logout() async {
    final ok = await showEclipseDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        title: const Text('Выйти из аккаунта?'),
        content:
            const Text('VPN будет отключён. Войти снова можно в любой момент.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Выйти')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _auth.logout();
    } catch (_) {}
    SessionService.setLoggedIn(false);
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _applyPromo() async {
    final code = _promoController.text.trim();
    if (code.isEmpty) return;
    final error = await _account.applyPromo(code);
    if (!mounted) return;
    setState(() => _promoMessage = error ?? 'Промокод применён');
  }

  Future<void> _openAvatarEditor() async {
    final changed = await AvatarEditor.show(context);
    if (changed == true) _load();
  }

  void _copy(String label, String? value) {
    if (value == null || value.isEmpty) return;
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$label скопирован')));
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: EclipseMotion.standard,
          switchInCurve: EclipseMotion.entrance,
          switchOutCurve: EclipseMotion.exit,
          child: _loading
              ? const _ProfileLoading(key: ValueKey('profile-loading'))
              : _error != null
                  ? _ProfileError(
                      key: const ValueKey('profile-error'),
                      message: _error!,
                      onRetry: _load,
                    )
                  : RefreshIndicator(
                      key: const ValueKey('profile-content'),
                      onRefresh: _load,
                      color: AppTheme.goldAccent,
                      backgroundColor: AppTheme.cardDark,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
                            children: [
                              EclipseReveal(
                                offset: const Offset(0, 8),
                                child: _topBar(),
                              ),
                              const SizedBox(height: 12),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 30),
                                child: _accountCard(),
                              ),
                              const SizedBox(height: 14),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 70),
                                child: SubscriptionCard(
                                  summary: SubscriptionSummary.build(
                                    session: _session!,
                                    devices: _devices,
                                  ),
                                  onRenew: _openPurchase,
                                  onKeys: _openKeys,
                                  onDevices: _openDevices,
                                ),
                              ),
                              const SizedBox(height: 14),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 110),
                                child: _menuSection(),
                              ),
                              if (_referral != null && _referral!.enabled) ...[
                                const SizedBox(height: 14),
                                EclipseReveal(
                                  delay: const Duration(milliseconds: 150),
                                  child: _referralCard(),
                                ),
                              ],
                              const SizedBox(height: 14),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 190),
                                child: _promoCard(),
                              ),
                              const SizedBox(height: 14),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 230),
                                child: _historyCard(),
                              ),
                              const SizedBox(height: 18),
                              EclipseReveal(
                                delay: const Duration(milliseconds: 270),
                                child: _logoutButton(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          _circleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Назад',
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Профиль',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Аккаунт и подписка',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          _circleButton(
            icon: Icons.settings_outlined,
            tooltip: 'Настройки',
            onTap: _openSettings,
          ),
        ],
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: EclipsePressable(
        onTap: onTap,
        hoverScale: 1.08,
        pressedScale: 0.94,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A2233), Color(0xFF101623)],
            ),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Icon(icon, size: 19, color: AppTheme.textSecondary),
        ),
      ),
    );
  }

  Future<void> _openPurchase() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const PurchaseScreen()));
    if (mounted) _load();
  }

  Future<void> _openKeys() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const KeysScreen()));
    if (mounted) _load();
  }

  Future<void> _openDevices() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const DevicesScreen()));
    if (mounted) _load();
  }

  Future<void> _openSupport() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const SupportScreen()));
    if (mounted) _load();
  }

  Widget _accountCard() {
    final session = _session!;
    final name = session.email?.isNotEmpty == true
        ? session.email!
        : (session.phone?.isNotEmpty == true ? session.phone! : 'ECLIPSE');
    final subtitle = switch (session.accountType) {
      'telegram' => 'Telegram-аккаунт',
      'phone' => 'Вход по телефону',
      'oauth' || 'oauth_new' => 'Вход через сервис',
      _ => 'Аккаунт сайта',
    };
    final phoneEmpty = session.phone?.isNotEmpty != true;
    final email = session.email;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    AppTheme.goldAccent
                        .withValues(alpha: AppTheme.isDark ? 0.11 : 0.07),
                    AppTheme.cardDark,
                  ),
                  EclipseDecoration.shade(AppTheme.cardDark, 0.80),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppTheme.goldAccent.withValues(alpha: 0.26),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Tooltip(
                      message: 'Изменить аватар',
                      child: EclipsePressable(
                        onTap: _openAvatarEditor,
                        hoverScale: 1.06,
                        pressedScale: 0.95,
                        child: _avatar(session.avatarBase64),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppTheme.goldAccent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    AppTheme.goldAccent.withValues(alpha: 0.26),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 14,
                                  color: AppTheme.goldAccent,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Баланс: ${session.balanceHuman ?? '0 ₽'}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.goldAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: AppTheme.cardBorder.withValues(alpha: 0.65),
                ),
                const SizedBox(height: 11),
                _infoRow(
                  Icons.phone_iphone_rounded,
                  phoneEmpty ? 'Телефон не привязан' : session.phone!,
                  muted: phoneEmpty,
                ),
                if (email != null && email.isNotEmpty && email != name) ...[
                  const SizedBox(height: 7),
                  _infoRow(Icons.alternate_email_rounded, email),
                ],
              ],
            ),
          ),
          Positioned(
            top: -54,
            right: -54,
            child: IgnorePointer(
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppTheme.goldAccent.withValues(alpha: 0.10),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, {bool muted = false}) {
    return Row(
      children: [
        Icon(
          icon,
          size: 14,
          color: muted ? AppTheme.textMuted : AppTheme.textSecondary,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: muted ? AppTheme.textMuted : AppTheme.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _avatar(String? base64) {
    Widget image;
    if (base64 != null && base64.isNotEmpty) {
      try {
        image = Image.memory(
          base64Decode(base64),
          fit: BoxFit.cover,
          width: 64,
          height: 64,
          errorBuilder: (_, __, ___) => _avatarFallback(),
        );
      } catch (_) {
        image = _avatarFallback();
      }
    } else {
      image = _avatarFallback();
    }
    return SizedBox(
      width: 68,
      height: 68,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [Color(0xFF243049), Color(0xFF0B111C)],
              ),
              border: Border.all(
                color: AppTheme.goldAccent.withValues(alpha: 0.82),
                width: 1.7,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.goldAccent.withValues(alpha: 0.16),
                  blurRadius: 14,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: image,
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    EclipseTokens.goldLight,
                    AppTheme.goldAccent,
                  ],
                ),
                border: Border.all(color: const Color(0xFF070B12), width: 2),
              ),
              child: const Icon(
                Icons.edit_rounded,
                size: 11,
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
        size: 30,
      );

  Widget _menuSection() {
    return Column(
      children: [
        EclipseTile(
          onTap: _openAvatarEditor,
          leading: const EclipseIconBadge(
            icon: Icons.account_circle_outlined,
            color: EclipseTokens.gold,
            size: 38,
          ),
          title: 'Аватар',
          subtitle: 'Своё фото или из Telegram',
          trailing: _chevron(),
        ),
        const SizedBox(height: 8),
        EclipseTile(
          onTap: _openKeys,
          leading: const EclipseIconBadge(
            icon: Icons.vpn_key_outlined,
            color: EclipseTokens.gold,
            size: 38,
          ),
          title: 'Мои ключи',
          subtitle: 'Трафик, QR-код, устройства',
          trailing: _chevron(),
        ),
        const SizedBox(height: 8),
        EclipseTile(
          onTap: _openSettings,
          leading: const EclipseIconBadge(
            icon: Icons.tune_rounded,
            color: EclipseTokens.gold,
            size: 38,
          ),
          title: 'Настройки',
          subtitle: 'Маршрутизация, автозапуск',
          trailing: _chevron(),
        ),
        const SizedBox(height: 8),
        EclipseTile(
          onTap: _openSupport,
          leading: const EclipseIconBadge(
            icon: Icons.support_agent_rounded,
            color: EclipseTokens.gold,
            size: 38,
          ),
          title: 'Поддержка',
          subtitle: 'Диагностика и помощь',
          trailing: _chevron(),
        ),
      ],
    );
  }

  Widget _chevron() => Icon(
        Icons.chevron_right_rounded,
        color: AppTheme.textMuted.withValues(alpha: 0.85),
        size: 20,
      );

  Widget _sectionHeader(IconData icon, String title, {Widget? trailing}) {
    return Row(
      children: [
        EclipseIconBadge(
          icon: icon,
          color: EclipseTokens.gold,
          size: 34,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _premiumCard(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: EclipseDecoration.surface(radius: 22),
        child: child,
      );

  Widget _referralCard() {
    final ref = _referral;
    if (ref == null || !ref.enabled) return const SizedBox.shrink();
    return _premiumCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            Icons.group_add_outlined,
            'Реферальная программа',
          ),
          const SizedBox(height: 12),
          Text(
            'Приглашено: ${ref.referralsCount}',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
          ),
          if (ref.referralLink != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AppTheme.cardDarkSecondary.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppTheme.cardBorder.withValues(alpha: 0.75),
                ),
              ),
              child: SelectableText(
                ref.referralLink!,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.35,
                  color: AppTheme.textSecondary,
                  fontFamily: 'Consolas',
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _copy('Реферальная ссылка', ref.referralLink),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontFamily: 'Segoe UI',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Скопировать ссылку'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _promoCard() {
    final message = _promoMessage;
    final success = message != null &&
        (message.contains('применён') || message.contains('убран'));
    return _premiumCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.local_offer_outlined, 'Промокод'),
          const SizedBox(height: 12),
          TextField(
            controller: _promoController,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'Введите промокод',
              prefixIcon: Icon(
                Icons.discount_outlined,
                size: 18,
                color: AppTheme.goldAccent.withValues(alpha: 0.8),
              ),
            ),
            onSubmitted: (_) => _applyPromo(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _applyPromo,
                    style: ElevatedButton.styleFrom(
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontFamily: 'Segoe UI',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Применить'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () async {
                    await _account.clearPromo();
                    if (mounted) {
                      setState(() => _promoMessage = 'Промокод убран');
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'Segoe UI',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Убрать'),
                ),
              ),
            ],
          ),
          AnimatedSwitcher(
            duration: EclipseMotion.standard,
            child: message == null
                ? const SizedBox.shrink()
                : Padding(
                    key: ValueKey(message),
                    padding: const EdgeInsets.only(top: 9),
                    child: Row(
                      children: [
                        Icon(
                          success
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          size: 15,
                          color: success
                              ? AppTheme.successGreen
                              : AppTheme.errorRed,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            message,
                            style: TextStyle(
                              color: success
                                  ? AppTheme.successGreen
                                  : AppTheme.errorRed,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _historyCard() {
    final history = _history;
    final items = history?.items ?? const [];
    final recent = items.take(20).toList();
    return _premiumCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            Icons.receipt_long_outlined,
            'История платежей',
            trailing: items.isEmpty
                ? null
                : Text(
                    '${items.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: AppTheme.textMuted.withValues(alpha: 0.7),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'История платежей пока пуста',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 16,
                  color: AppTheme.cardBorder.withValues(alpha: 0.45),
                ),
              _historyRow(recent[i]),
            ],
        ],
      ),
    );
  }

  Widget _historyRow(HistoryItem item) {
    final positive = item.cents >= 0;
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppTheme.goldAccent.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppTheme.goldAccent.withValues(alpha: 0.16),
            ),
          ),
          child: Icon(
            positive ? Icons.south_west_rounded : Icons.north_east_rounded,
            size: 15,
            color: AppTheme.goldAccent,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.dateText,
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          item.amountText,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: positive ? AppTheme.successGreen : AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _logoutButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: _logout,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.errorRed,
          backgroundColor: AppTheme.errorRed.withValues(alpha: 0.04),
          side: BorderSide(
            color: AppTheme.errorRed.withValues(alpha: 0.45),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontFamily: 'Segoe UI',
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text('Выйти из аккаунта'),
      ),
    );
  }
}

class _ProfileLoading extends StatelessWidget {
  const _ProfileLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EclipseLogo(size: 58),
          const SizedBox(height: 16),
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppTheme.goldAccent,
              backgroundColor: AppTheme.goldAccent.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Загружаем профиль…',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ProfileError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EclipseIconBadge(
              icon: Icons.cloud_off_rounded,
              color: AppTheme.errorRed,
              size: 56,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}
