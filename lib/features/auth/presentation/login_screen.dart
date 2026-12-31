import 'package:flutter/material.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/auth_api.dart';
import '../../../core/motion/app_motion.dart';
import '../../../core/services/oauth_providers_service.dart';
import '../../../core/services/oauth_service.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/eclipse_logo.dart';
import '../../import/presentation/import_screen.dart';
import 'phone_login_screen.dart';

/// Содержимое экрана входа — по Android-приложению:
/// логотип затмения, ECLIPSE / Unlimited, подзаголовок,
/// две золотые пилюли соцвхода (только включённые в боте), две контурные (код бота / телефон),
/// серая подсказка. Нижняя навигация рисуется оболочкой MainScreen.
class LoginContent extends StatefulWidget {
  final VoidCallback onLoggedIn;

  const LoginContent({super.key, required this.onLoggedIn});

  @override
  State<LoginContent> createState() => _LoginContentState();
}

class _LoginContentState extends State<LoginContent> {
  final _codeController = TextEditingController();
  final _authApi = AuthApi();
  final _oauthService = OAuthService();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _finishLogin() {
    SessionService.setLoggedIn(true);
    widget.onLoggedIn();
  }

  Future<void> _loginWithCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _errorMessage = 'Введите код доступа');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _authApi.loginWithCode(code);
      if (!mounted) return;
      _finishLogin();
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (e) {
      setState(() => _errorMessage = 'Ошибка сети. Проверьте подключение.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithOAuth(OAuthProvider provider) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _oauthService.signInWithProvider(provider);
      if (!mounted) return;
      _finishLogin();
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Ошибка авторизации: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showPhoneNotice() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
    );
    if (ok == true) _finishLogin();
  }

  Future<void> _openImport() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ImportScreen()),
    );
  }

  void _showCodeDialog() {
    showEclipseDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppTheme.cardBorder),
        ),
        title: Text(
          'Код из Telegram-бота',
          style: TextStyle(
              color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: _codeController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Введите код',
            prefixIcon: Icon(Icons.key, color: AppTheme.goldAccent),
          ),
          style: TextStyle(color: AppTheme.textPrimary),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            Navigator.pop(ctx);
            _loginWithCode();
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Отмена', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _loginWithCode();
            },
            child: const Text('Войти'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.eclipseBlack,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                const EclipseLogo(size: 150),
                const SizedBox(height: 12),
                const EclipseWordmark(large: true),
                const SizedBox(height: 4),
                const SizedBox(height: 16),
                Text(
                  'VPN без сложных настроек',
                  style: TextStyle(fontSize: 15, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 32),
                AnimatedSize(
                  duration: EclipseMotion.standard,
                  curve: EclipseMotion.standardCurve,
                  alignment: Alignment.topCenter,
                  child: ValueListenableBuilder<Set<String>>(
                    valueListenable: OAuthProvidersService.instance.providers,
                    builder: (context, enabled, _) => Column(
                      children: [
                        if (enabled.contains('google')) ...[
                          _PillButton(
                            label: 'Войти через Google',
                            gold: true,
                            onPressed: _isLoading
                                ? null
                                : () => _loginWithOAuth(OAuthProvider.google),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (enabled.contains('yandex')) ...[
                          _PillButton(
                            label: 'Войти через Яндекс',
                            gold: true,
                            onPressed: _isLoading
                                ? null
                                : () => _loginWithOAuth(OAuthProvider.yandex),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  ),
                ),
                _PillButton(
                  label: 'Код из Telegram-бота',
                  gold: false,
                  onPressed: _isLoading ? null : _showCodeDialog,
                ),
                const SizedBox(height: 14),
                _PillButton(
                  label: 'Войти по номеру телефона',
                  gold: false,
                  onPressed: _isLoading ? null : _showPhoneNotice,
                ),
                const SizedBox(height: 14),
                _PillButton(
                  label: 'У меня есть ссылка на подписку',
                  gold: false,
                  onPressed: _isLoading ? null : _openImport,
                ),
                const SizedBox(height: 18),
                EclipseFadeSize(
                  child: _isLoading
                      ? Padding(
                          key: const ValueKey('login-loading'),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppTheme.goldAccent),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('login-idle')),
                ),
                EclipseFadeSize(
                  child: _errorMessage != null
                      ? Padding(
                          key: const ValueKey('login-error'),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppTheme.errorRed, fontSize: 13),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('login-no-error')),
                ),
                Text(
                  'Уже покупали через бота? Войдите кодом из бота —\nподписка и баланс подтянутся.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Пилюля-кнопка как в Android: золотой градиент с тёмным текстом
/// или контур с золотой рамкой и белым текстом.
class _PillButton extends StatelessWidget {
  final String label;
  final bool gold;
  final VoidCallback? onPressed;

  const _PillButton({
    required this.label,
    required this.gold,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (gold) {
      return SizedBox(
        width: double.infinity,
        height: 56,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppTheme.goldGradient,
            borderRadius: BorderRadius.circular(28),
          ),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: AppTheme.onGold,
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: const StadiumBorder(),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.textPrimary,
          side: BorderSide(color: AppTheme.goldAccent, width: 1.5),
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
