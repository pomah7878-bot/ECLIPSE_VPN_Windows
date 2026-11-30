import 'package:flutter/material.dart';

import '../../../core/services/site_test_service.dart';
import '../../../core/theme/app_theme.dart';

/// Shows which services are reachable through the active tunnel.
class SiteTestScreen extends StatefulWidget {
  const SiteTestScreen({super.key});

  @override
  State<SiteTestScreen> createState() => _SiteTestScreenState();
}

class _SiteTestScreenState extends State<SiteTestScreen> {
  final _service = SiteTestService.instance;

  @override
  void initState() {
    super.initState();
    if (_service.results.value.isEmpty && !_service.checking.value) {
      _service.run();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.eclipseBlack,
      appBar: AppBar(title: const Text('Проверка сайтов')),
      body: ValueListenableBuilder<List<SiteTestResult>>(
        valueListenable: _service.results,
        builder: (context, results, _) {
          return ValueListenableBuilder<bool>(
            valueListenable: _service.checking,
            builder: (context, checking, _) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Запросы идут через активный VPN. Красная строка — проверка не получила ответа, сайт может работать в браузере.',
                    style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: AppTheme.cardDark,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Доступность сервисов',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _service.summary,
                            style: TextStyle(fontSize: 14, color: AppTheme.goldAccent),
                          ),
                          const SizedBox(height: 10),
                          ...results.map(_row),
                          if (checking && results.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: LinearProgressIndicator(),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: checking ? null : () => _service.run(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.goldAccent,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(checking ? 'Проверяем…' : 'Повторить проверку'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Отправляется обычный запрос к сайту — без cookie и данных аккаунта.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _row(SiteTestResult r) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(
            r.ok ? Icons.check_circle : Icons.error_outline,
            color: r.ok ? Colors.green : AppTheme.errorRed,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.target.name,
                  style: TextStyle(fontSize: 15, color: AppTheme.textPrimary),
                ),
                Text(
                  r.detail,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
