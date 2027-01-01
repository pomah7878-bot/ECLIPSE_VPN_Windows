import 'package:eclipse_vpn_windows/core/motion/app_motion.dart';
import 'package:eclipse_vpn_windows/core/widgets/eclipse_backdrop.dart';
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

  testWidgets('переход страницы не растворяет её фон вместе с контентом', (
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
    await tester.pump(const Duration(milliseconds: 100));

    // У каждой страницы собственный непрозрачный фон. Он не должен попадать
    // под FadeTransition: иначе сквозь новый экран просвечивает предыдущий.
    final backdrops = find.byType(EclipseBackdrop);
    expect(backdrops, findsWidgets);
    expect(
      find.ancestor(of: backdrops, matching: find.byType(FadeTransition)),
      findsNothing,
    );
    expect(find.text('Second screen'), findsOneWidget);

    await tester.pumpAndSettle();
  });

  testWidgets('EclipseScreenSwitcher сразу убирает старый экран', (
    tester,
  ) async {
    final showSecond = ValueNotifier<bool>(false);
    addTearDown(showSecond.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: showSecond,
          builder: (_, second, __) => EclipseScreenSwitcher(
            child: second
                ? const KeyedSubtree(
                    key: ValueKey('second'),
                    child: Center(child: Text('Second screen')),
                  )
                : const KeyedSubtree(
                    key: ValueKey('first'),
                    child: Center(child: Text('First screen')),
                  ),
          ),
        ),
      ),
    );
    expect(find.text('First screen'), findsOneWidget);

    showSecond.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('First screen'), findsNothing);
    expect(find.text('Second screen'), findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.ancestor(
          of: find.text('Second screen'), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, greaterThan(0));
    expect(opacity.opacity, lessThan(1));

    await tester.pumpAndSettle();
    expect(find.text('Second screen'), findsOneWidget);
  });

  testWidgets('фон маршрута перестраивается при смене темы', (tester) async {
    Widget app(ThemeData theme) => MaterialApp(
          theme: theme,
          home: const Scaffold(body: EclipseBackdrop()),
        );

    await tester.pumpWidget(app(ThemeData.dark()));
    await tester.pumpWidget(app(ThemeData.light()));
    await tester.pump(const Duration(milliseconds: 400));

    final container = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(EclipseBackdrop),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = container.decoration! as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    // Светлая подложка после переключения темы — не застывший тёмный градиент.
    expect(gradient.colors.first, isNot(const Color(0xFF0D1320)));
  });
}
