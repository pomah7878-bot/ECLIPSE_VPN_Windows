import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/ad_block_service.dart';
import '../../../core/theme/app_theme.dart';

/// Единые списки рекламы: общий базовый список, свои домены и импорт.
class AdBlockScreen extends StatefulWidget {
  const AdBlockScreen({super.key});

  @override
  State<AdBlockScreen> createState() => _AdBlockScreenState();
}

class _AdBlockScreenState extends State<AdBlockScreen> {
  final _custom = TextEditingController();
  final _imported = TextEditingController();

  @override
  void initState() {
    super.initState();
    final service = AdBlockService();
    _custom.text = service.customText;
    _imported.text = service.importedText;
  }

  @override
  void dispose() {
    _custom.dispose();
    _imported.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final service = AdBlockService();
    await service.setCustom(_custom.text);
    await service.setImported(_imported.text);
    unawaited(service.pushToAccount());
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Сохранено. Переподключите VPN.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = AdBlockService();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Списки рекламы')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Базовый список из ${service.ruleCount} доменов одинаков на телефоне, TV и Windows. '
            'Свои домены и импорт добавляются к нему; !домен — исключить. '
            'Изменения применяются при следующем подключении.',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Блокировка рекламы'),
            value: service.enabled,
            activeTrackColor: AppTheme.goldAccent,
            activeThumbColor: AppTheme.onGold,
            inactiveThumbColor: AppTheme.textSecondary,
            inactiveTrackColor: AppTheme.cardBorder,
            trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            onChanged: (value) async {
              await service.setEnabled(value);
              unawaited(service.pushToAccount());
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _custom,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Свои домены, по одному в строке',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _imported,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Импорт списка: домены, hosts, ||домен^',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Формат: домен, ||домен^, *.домен, hosts-запись, # комментарий, !домен — исключить.',
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              ElevatedButton(onPressed: _save, child: const Text('Сохранить')),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: service.defaultText));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Базовый список скопирован')),
                  );
                },
                child: const Text('Скопировать базовый список'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
