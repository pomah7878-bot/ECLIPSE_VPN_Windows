import 'package:eclipse_vpn_windows/core/theme/app_theme.dart';
import 'package:eclipse_vpn_windows/core/widgets/eclipse_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Пиксельная проверка брендового переключателя: ползунок должен быть виден
/// в обоих состояниях и обеих темах (золото на золоте сливалось).
void main() {
  Future<void> pump(WidgetTester tester, {required bool on, required bool dark}) async {
    AppTheme.apply(dark);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.currentTheme,
      home: Scaffold(
        backgroundColor: AppTheme.eclipseBlack,
        body: Center(child: EclipseSwitch(value: on, onChanged: (_) {})),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('включён, тёмная тема', (tester) async {
    await pump(tester, on: true, dark: true);
    await expectLater(find.byType(EclipseSwitch), matchesGoldenFile('goldens/switch_on_dark.png'));
  });

  testWidgets('выключен, тёмная тема', (tester) async {
    await pump(tester, on: false, dark: true);
    await expectLater(find.byType(EclipseSwitch), matchesGoldenFile('goldens/switch_off_dark.png'));
  });

  testWidgets('включён, светлая тема', (tester) async {
    await pump(tester, on: true, dark: false);
    await expectLater(find.byType(EclipseSwitch), matchesGoldenFile('goldens/switch_on_light.png'));
  });

  testWidgets('выключен, светлая тема', (tester) async {
    await pump(tester, on: false, dark: false);
    await expectLater(find.byType(EclipseSwitch), matchesGoldenFile('goldens/switch_off_light.png'));
  });
}
