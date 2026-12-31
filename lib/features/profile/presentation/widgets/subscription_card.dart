import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/theme/eclipse_decoration.dart';
import '../../domain/subscription_summary.dart';

/// Премиальная карточка подписки в профиле: статус, тариф, остаток дней,
/// трафик и устройства. Композиция и данные — из существующей модели
/// [SubscriptionSummary], без изменений логики.
class SubscriptionCard extends StatelessWidget {
  const SubscriptionCard({
    super.key,
    required this.summary,
    this.onRenew,
    this.onKeys,
    this.onDevices,
  });

  final SubscriptionSummary summary;
  final VoidCallback? onRenew;
  final VoidCallback? onKeys;
  final VoidCallback? onDevices;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.goldAccent;
    final statusColor = switch (summary.level) {
      SubscriptionLevel.expired => AppTheme.errorRed,
      SubscriptionLevel.expiring => accent,
      SubscriptionLevel.active => AppTheme.successGreen,
      SubscriptionLevel.none => AppTheme.textMuted,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(EclipseTokens.radiusXl),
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
                    accent.withValues(alpha: AppTheme.isDark ? 0.15 : 0.09),
                    AppTheme.cardDark,
                  ),
                  EclipseDecoration.shade(AppTheme.cardDark, 0.82),
                ],
              ),
              borderRadius: BorderRadius.circular(EclipseTokens.radiusXl),
              border: Border.all(
                color: accent.withValues(alpha: 0.38),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: accent.withValues(alpha: 0.08),
                  blurRadius: 30,
                  spreadRadius: -6,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _badge(summary.statusLabel, statusColor),
                    const Spacer(),
                    if (summary.planBadge != null)
                      _badge(summary.planBadge!, accent),
                  ],
                ),
                if (summary.tariff.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    summary.tariff,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        summary.bigText,
                        style: TextStyle(
                          fontSize: 30,
                          height: 1.04,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: statusColor,
                        ),
                      ),
                    ),
                    if (summary.subText != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          summary.subText!,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                if (summary.trafficText != null) ...[
                  const SizedBox(height: 16),
                  _metricRow('Трафик', summary.trafficText!),
                  if (summary.trafficPercent != null)
                    _bar(summary.trafficPercent!, accent),
                ],
                if (summary.devicesText != null) ...[
                  const SizedBox(height: 12),
                  _metricRow('Устройства', summary.devicesText!),
                  if (summary.devicesPercent != null)
                    _bar(summary.devicesPercent!, accent),
                ],
                if (summary.warningText != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        summary.level == SubscriptionLevel.expired
                            ? Icons.error_outline_rounded
                            : Icons.schedule_rounded,
                        size: 16,
                        color: statusColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          summary.warningText!,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (summary.ctaText != null) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: onRenew,
                      icon: Icon(
                        summary.level == SubscriptionLevel.none
                            ? Icons.shopping_bag_outlined
                            : Icons.refresh_rounded,
                        size: 18,
                      ),
                      label: Text(summary.ctaText!),
                    ),
                  ),
                ],
                if (onKeys != null || onDevices != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (onKeys != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onKeys,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontFamily: 'Segoe UI',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            icon: const Icon(Icons.vpn_key_outlined, size: 16),
                            label: const Text('Мои ключи'),
                          ),
                        ),
                      if (onKeys != null && onDevices != null)
                        const SizedBox(width: 10),
                      if (onDevices != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onDevices,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              textStyle: const TextStyle(
                                fontSize: 13,
                                fontFamily: 'Segoe UI',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            icon: const Icon(Icons.devices_rounded, size: 16),
                            label: const Text('Устройства'),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            top: -34,
            right: -44,
            child: IgnorePointer(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: 0.10),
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

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(EclipseTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: color,
        ),
      ),
    );
  }

  Widget _metricRow(String title, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _bar(double percent, Color color) {
    final target = (percent / 100).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: target),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => SizedBox(
            height: 6,
            child: LinearProgressIndicator(
              value: value,
              backgroundColor: AppTheme.cardBorder.withValues(alpha: 0.7),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
      ),
    );
  }
}
