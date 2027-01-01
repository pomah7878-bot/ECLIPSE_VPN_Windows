import 'package:flutter/material.dart';

import '../widgets/eclipse_backdrop.dart';

/// Единая motion-система ECLIPSE VPN для Windows.
///
/// Все переходы и микроанимации используют одну шкалу длительностей и кривые,
/// поэтому интерфейс ощущается цельным: быстрый отклик на нажатие, мягкое
/// появление контента и спокойный переход между экранами.
abstract final class EclipseMotion {
  /// Отклик на нажатие — ощутимая, но не задерживающая обратная связь.
  static const Duration fast = Duration(milliseconds: 150);

  /// Стандартная смена состояния (вкладки, диалоги, hover).
  static const Duration standard = Duration(milliseconds: 260);

  /// Подчёркнутый переход для входа экрана/крупных состояний.
  static const Duration emphasized = Duration(milliseconds: 360);

  /// Появление контента на первом кадре экрана.
  static const Duration reveal = Duration(milliseconds: 520);

  /// Кривая «вход с замедлением»: быстрый старт и очень мягкая остановка.
  static const Curve entrance = Cubic(0.16, 1, 0.3, 1);

  /// Симметричная стандартная кривая для смены состояний.
  static const Curve standardCurve = Cubic(0.2, 0, 0, 1);

  /// Кривая ухода: ускорение к конечной точке.
  static const Curve exit = Cubic(0.4, 0, 1, 1);

  /// Мягкая кривая для hover/press.
  static const Curve gentle = Curves.easeOutCubic;
}

/// Плавный переход между экранами: входящая страница поднимается на несколько
/// пикселей, а её контент мягко проявляется и чуть увеличивается.
///
/// Фон у каждого маршрута собственный и всегда непрозрачный. Поэтому
/// затемнение или масштабирование контента не открывает предыдущий экран:
/// старые и новые страницы не накладываются друг на друга. Работает для push
/// и pop, уважает «уменьшение движения».
class EclipsePageTransitionsBuilder extends PageTransitionsBuilder {
  const EclipsePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      return _EclipseRouteSurface(child: child);
    }
    final incoming = CurvedAnimation(
      parent: animation,
      curve: EclipseMotion.entrance,
      reverseCurve: EclipseMotion.exit,
    );
    // Непрозрачный фон остаётся на месте, а контент проявляется поверх него.
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.032),
        end: Offset.zero,
      ).animate(incoming),
      child: _EclipseRouteSurface(
        child: FadeTransition(
          opacity: incoming,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.992, end: 1).animate(incoming),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Полноэкранная подложка маршрута: собственный космический фон и контент
/// поверх него. Слой непрозрачен с первого кадра перехода, поэтому новый
/// экран закрывает предыдущий, а не смешивается с ним.
class _EclipseRouteSurface extends StatelessWidget {
  final Widget child;

  const _EclipseRouteSurface({required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const EclipseBackdrop(),
        child,
      ],
    );
  }
}

/// Меняет полноэкранное содержимое без одновременного показа старого
/// и нового экранов. Новый ребёнок должен иметь уникальный [Key]: по его
/// смене запускается плавное появление поверх фона. Предыдущий экран
/// заменяется сразу и больше не рисуется, поэтому содержимое не смешивается.
///
/// Подходит для однонаправленных переключателей (онбординг → приложение,
/// разблокировано → PIN-код), где сохранять состояние старого экрана не нужно.
class EclipseScreenSwitcher extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const EclipseScreenSwitcher({
    super.key,
    required this.child,
    this.duration = EclipseMotion.standard,
  });

  @override
  State<EclipseScreenSwitcher> createState() => _EclipseScreenSwitcherState();
}

class _EclipseScreenSwitcherState extends State<EclipseScreenSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..value = 1;
  }

  @override
  void didUpdateWidget(covariant EclipseScreenSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child.key == oldWidget.child.key) return;
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final t = EclipseMotion.entrance.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: Transform.scale(
              scale: 0.992 + 0.008 * t,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Нажимаемая поверхность: мягко увеличивается при наведении и сжимается
/// при нажатии. Не перехватывает событие, если [onTap] равен null.
class EclipsePressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double hoverScale;
  final double pressedScale;
  final Duration duration;
  final ValueChanged<bool>? onHoverChanged;

  const EclipsePressable({
    super.key,
    required this.child,
    this.onTap,
    this.hoverScale = 1.015,
    this.pressedScale = 0.985,
    this.duration = EclipseMotion.standard,
    this.onHoverChanged,
  });

  @override
  State<EclipsePressable> createState() => _EclipsePressableState();
}

class _EclipsePressableState extends State<EclipsePressable> {
  bool _hovered = false;
  bool _pressed = false;

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
    widget.onHoverChanged?.call(value);
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final scale = enabled && !reduce
        ? (_pressed
            ? widget.pressedScale
            : (_hovered ? widget.hoverScale : 1.0))
        : 1.0;
    final scaled = AnimatedScale(
      scale: scale,
      alignment: Alignment.center,
      duration: _pressed ? EclipseMotion.fast : widget.duration,
      curve: _pressed ? EclipseMotion.gentle : EclipseMotion.standardCurve,
      child: widget.child,
    );
    if (!enabled) return scaled;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHovered(true),
      onExit: (_) {
        _setHovered(false);
        _setPressed(false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: scaled,
      ),
    );
  }
}

/// Плавно раскрывает/сворачивает блок по высоте с мягким проявлением.
/// Удобно для ошибок, предупреждений и дополнительных секций.
class EclipseFadeSize extends StatelessWidget {
  final Widget child;

  const EclipseFadeSize({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : EclipseMotion.standard,
      switchInCurve: EclipseMotion.entrance,
      switchOutCurve: EclipseMotion.exit,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: child,
    );
  }
}

/// Мягкое появление блока с задержкой: используется для каскадного входа
/// карточек на экране. Уважает системное «уменьшение движения».
class EclipseReveal extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  const EclipseReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = EclipseMotion.reveal,
    this.offset = const Offset(0, 18),
  });

  @override
  State<EclipseReveal> createState() => _EclipseRevealState();
}

class _EclipseRevealState extends State<EclipseReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _play();
  }

  Future<void> _play() async {
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      _controller.value = 1;
      return;
    }
    if (widget.delay > Duration.zero) {
      await Future<void>.delayed(widget.delay);
    }
    if (!mounted) return;
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = EclipseMotion.entrance.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(
              widget.offset.dx * (1 - t),
              widget.offset.dy * (1 - t),
            ),
            child: child,
          ),
        );
      },
    );
  }
}

/// Брендовый диалог: затемнение фона и мягкое появление карточки
/// (fade + scale). Заменяет стандартный showDialog во всём приложении.
Future<T?> showEclipseDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
}) {
  final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.78),
    transitionDuration: reduce ? Duration.zero : EclipseMotion.standard,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: EclipseMotion.entrance,
        reverseCurve: EclipseMotion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}
