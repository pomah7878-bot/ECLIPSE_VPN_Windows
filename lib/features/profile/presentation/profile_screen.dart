import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/api/account_api.dart';
import '../../../core/api/auth_api.dart';
import '../../../core/motion/app_motion.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/eclipse_decoration.dart';
import '../../../core/widgets/avatar_editor.dart';
import '../../keys/presentation/keys_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../support/presentation/support_screen.dart';
import '../../../core/api/keys_api.dart';
import '../../devices/presentation/devices_screen.dart';
import '../../purchase/presentation/purchase_screen.dart';
import '../domain/subscription_summary.dart';
import 'widgets/subscription_card.dart';

/// Профиль клиента — как в Android: аккаунт, баланс, ключи, реферал,
/// промокод, история платежей, настройки и выход.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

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
    _load();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Профиль')),
      body: AnimatedSwitcher(
        duration: EclipseMotion.standard,
        switchInCurve: EclipseMotion.entrance,
        switchOutCurve: EclipseMotion.exit,
        child: _loading
            ? Center(
                key: const ValueKey('profile-loading'),
                child: CircularProgressIndicator(color: AppTheme.goldAccent),
              )
            : _error != null
                ? Center(
                    key: const ValueKey('profile-error'),
                    child: Text(_error!,
                        style: TextStyle(color: AppTheme.errorRed)),
                  )
                : RefreshIndicator(
                    key: const ValueKey('profile-content'),
                    onRefresh: _load,
                    color: AppTheme.goldAccent,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        EclipseReveal(child: _accountCard()),
                        const SizedBox(height: 14),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 50),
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
                          delay: const Duration(milliseconds: 90),
                          child: _menuCard(),
                        ),
                        const SizedBox(height: 14),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 130),
                          child: _referralCard(),
                        ),
                        const SizedBox(height: 14),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 170),
                          child: _promoCard(),
                        ),
                        const SizedBox(height: 14),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 210),
                          child: _historyCard(),
                        ),
                        const SizedBox(height: 18),
                        EclipseReveal(
                          delay: const Duration(milliseconds: 250),
                          child: OutlinedButton(
                            onPressed: _logout,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.errorRed,
                              side: BorderSide(color: AppTheme.errorRed),
                            ),
                            child: const Text('Выйти'),
                          ),
                        ),
                      ],
                    ),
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: EclipseDecoration.surface(),
      child: Row(
        children: [
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: _openAvatarEditor,
              child: Tooltip(
                message: 'Изменить аватар',
                child: _avatar(session.avatarBase64),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                const SizedBox(height: 8),
                Text('Баланс: ${session.balanceHuman ?? '0 ₽'}',
                    style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.goldAccent,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                  session.phone?.isNotEmpty == true
                      ? 'Телефон: ${session.phone}'
                      : 'Телефон не привязан',
                  style:
                      TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                ),
                if (session.email?.isNotEmpty == true &&
                    session.email != name) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Email: ${session.email}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(String? base64) {
    if (base64 != null && base64.isNotEmpty) {
      try {
        return CircleAvatar(
            radius: 30, backgroundImage: MemoryImage(base64Decode(base64)));
      } catch (_) {}
    }
    return CircleAvatar(
      radius: 30,
      backgroundColor: AppTheme.cardDarkSecondary,
      child: Icon(Icons.person, color: AppTheme.goldAccent, size: 30),
    );
  }

  Widget _menuCard() {
    return _card(Column(
      children: [
        _row(Icons.account_circle_outlined, 'Аватар',
            'своё фото или из Telegram', _openAvatarEditor),
        _divider(),
        _row(Icons.vpn_key_outlined, 'Мои ключи', 'трафик, QR, устройства', () {
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => const KeysScreen()));
        }),
        _divider(),
        _row(Icons.settings_outlined, 'Настройки', 'маршрутизация, автозапуск',
            () {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()));
        }),
        _divider(),
        _row(Icons.support_agent, 'Поддержка', 'диагностика и помощь', () {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SupportScreen()));
        }),
      ],
    ));
  }

  Widget _referralCard() {
    final ref = _referral;
    if (ref == null || !ref.enabled) return const SizedBox.shrink();
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Реферальная программа',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
        Text('Приглашено: ${ref.referralsCount}',
            style: TextStyle(color: AppTheme.textSecondary)),
        if (ref.referralLink != null) ...[
          const SizedBox(height: 10),
          SelectableText(ref.referralLink!,
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _copy('Реферальная ссылка', ref.referralLink),
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Скопировать ссылку'),
          ),
        ],
      ],
    ));
  }

  Widget _promoCard() {
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Промокод',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 10),
        TextField(
          controller: _promoController,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'Введите промокод'),
          onSubmitted: (_) => _applyPromo(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                  onPressed: _applyPromo, child: const Text('Применить')),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () async {
                await _account.clearPromo();
                if (mounted) setState(() => _promoMessage = 'Промокод убран');
              },
              child: const Text('Убрать'),
            ),
          ],
        ),
        if (_promoMessage != null) ...[
          const SizedBox(height: 8),
          Text(_promoMessage!,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        ],
      ],
    ));
  }

  Widget _historyCard() {
    final history = _history;
    if (history == null || history.items.isEmpty) {
      return _card(Text('История платежей пока пуста',
          style: TextStyle(color: AppTheme.textMuted)));
    }
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('История платежей',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
        ...history.items.take(20).map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: const TextStyle(fontSize: 13)),
                        Text(item.dateText,
                            style: TextStyle(
                                fontSize: 11, color: AppTheme.textMuted)),
                      ],
                    ),
                  ),
                  Text(
                    item.amountText,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: item.cents >= 0
                          ? AppTheme.successGreen
                          : AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            )),
      ],
    ));
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: EclipseDecoration.surface(radius: 20),
        child: child,
      );

  Widget _row(
      IconData icon, String title, String subtitle, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.goldAccent, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(subtitle,
                      style:
                          TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppTheme.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _divider() => Divider(color: AppTheme.cardBorder, height: 1);
}
