import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/subscription_summary.dart';

/// Акцентная карточка подписки в профиле: статус, тариф, остаток дней,
/// трафик и устройства. Та же композиция, что в Android-клиенте.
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
    return Container(
      padding: const EdgeInsets.all(EclipseTokens.spaceLg + 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: AppTheme.isDark ? 0.16 : 0.10),
            AppTheme.cardDark,
          ],
        ),
        borderRadius: BorderRadius.circular(EclipseTokens.radiusXl),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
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
              if (summary.planBadge != null) _badge(summary.planBadge!, accent),
            ],
          ),
          if (summary.tariff.isNotEmpty) ...[
            const SizedBox(height: EclipseTokens.spaceMd),
            Text(
              summary.tariff,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: EclipseTokens.title,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: EclipseTokens.spaceMd),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  summary.bigText,
                  style: TextStyle(
                    fontSize: 28,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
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
                    style: TextStyle(fontSize: EclipseTokens.caption + 1, color: AppTheme.textMuted),
                  ),
                ),
            ],
          ),
          if (summary.trafficText != null) ...[
            const SizedBox(height: EclipseTokens.spaceLg),
            _metricRow('Трафик', summary.trafficText!),
            if (summary.trafficPercent != null) _bar(summary.trafficPercent!, accent),
          ],
          if (summary.devicesText != null) ...[
            const SizedBox(height: EclipseTokens.spaceMd),
            _metricRow('Устройства', summary.devicesText!),
            if (summary.devicesPercent != null) _bar(summary.devicesPercent!, accent),
          ],
          if (summary.warningText != null) ...[
            const SizedBox(height: EclipseTokens.spaceMd),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  summary.level == SubscriptionLevel.expired
                      ? Icons.error_outline
                      : Icons.schedule,
                  size: 16,
                  color: statusColor,
                ),
                const SizedBox(width: EclipseTokens.spaceSm),
                Expanded(
                  child: Text(
                    summary.warningText!,
                    style: TextStyle(fontSize: EclipseTokens.caption + 1, color: statusColor),
                  ),
                ),
              ],
            ),
          ],
          if (summary.ctaText != null) ...[
            const SizedBox(height: EclipseTokens.spaceLg),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onRenew,
                icon: Icon(
                  summary.level == SubscriptionLevel.none
                      ? Icons.shopping_bag_outlined
                      : Icons.refresh,
                  size: 18,
                ),
                label: Text(summary.ctaText!),
              ),
            ),
          ],
          if (onKeys != null || onDevices != null) ...[
            const SizedBox(height: EclipseTokens.spaceSm),
            Wrap(
              spacing: EclipseTokens.spaceSm,
              children: [
                if (onKeys != null)
                  TextButton.icon(
                    onPressed: onKeys,
                    icon: const Icon(Icons.vpn_key_outlined, size: 16),
                    label: const Text('Мои ключи'),
                  ),
                if (onDevices != null)
                  TextButton.icon(
                    onPressed: onDevices,
                    icon: const Icon(Icons.devices, size: 16),
                    label: const Text('Устройства'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EclipseTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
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
            style: TextStyle(fontSize: EclipseTokens.caption + 1, color: AppTheme.textSecondary),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: EclipseTokens.caption + 1,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _bar(double percent, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: (percent / 100).clamp(0, 1),
          minHeight: 6,
          backgroundColor: AppTheme.cardBorder,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    );
  }
}
