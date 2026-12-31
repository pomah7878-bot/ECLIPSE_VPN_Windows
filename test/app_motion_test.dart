import 'package:eclipse_vpn_windows/core/motion/app_motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('EclipseReveal плавно проявляет блок после задержки', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EclipseReveal(
          delay: Duration(milliseconds: 50),
          duration: Duration(milliseconds: 300),
          child: Text('revealed'),
        ),
      ),
    );

    expect(find.text('revealed'), findsOneWidget);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);

    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 150));
    final mid = tester.widget<Opacity>(find.byType(Opacity)).opacity;
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));

    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });

  testWidgets('EclipsePressable увеличивается при наведении и вызывает onTap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: EclipsePressable(
            onTap: () => taps++,
            child: const SizedBox(
              width: 120,
              height: 64,
              child: Center(child: Text('Press')),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(find.text('Press')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      greaterThan(1),
    );

    await tester.tap(find.text('Press'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    await gesture.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      1,
    );
  });

  testWidgets('showEclipseDialog открывает и закрывает диалог с анимацией', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                showEclipseDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Motion dialog'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Motion dialog'), findsOneWidget);
    expect(find.byType(FadeTransition), findsWidgets);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Motion dialog'), findsNothing);
  });

  testWidgets('страницы приложения используют EclipsePageTransitionsBuilder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          pageTransitionsTheme: PageTransitionsTheme(
            builders: {
              for (final platform in TargetPlatform.values)
                platform: const EclipsePageTransitionsBuilder(),
            },
          ),
        ),
        home: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: Center(child: Text('Second screen')),
                    ),
                  ),
                );
              },
              child: const Text('Go'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.text('Second screen'), findsOneWidget);
    expect(find.byType(FadeTransition), findsWidgets);
    expect(find.byType(SlideTransition), findsWidgets);
    expect(find.byType(ScaleTransition), findsWidgets);

    await tester.pumpAndSettle();
    expect(find.text('Second screen'), findsOneWidget);
  });
}
