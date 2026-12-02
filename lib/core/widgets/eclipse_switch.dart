import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Брендовый переключатель: включён — золотой трек с ТЁМНЫМ ползунком
/// (золото на золоте сливалось и ползунок был не виден), выключен —
/// тёмный трек со светлым ползунком. Цвета адаптивные под тему.
class EclipseSwitch extends StatelessWidget {
  const EclipseSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppTheme.goldAccent,
      activeThumbColor: AppTheme.onGold,
      inactiveThumbColor: AppTheme.textSecondary,
      inactiveTrackColor: AppTheme.cardBorder,
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    );
  }
}
