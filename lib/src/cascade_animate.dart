import 'dart:async';
import 'package:flutter/material.dart';

/// Built-in animation presets users can pick from.
enum AnimationPreset {
  fade,
  slideUp,
  slideDown,
  slideLeft,
  slideRight,
  scaleIn,
  rotateIn,
  fadeScale,
  fadeSlideUp,
}

/// Controller to replay/forward/reverse the whole sequence, awaitable.
class SequenceController {
  _SequencerState? _state;

  Future<void> replay() => _state?._replayAndWait() ?? Future.value();
  Future<void> forward() => _state?._forwardAndWait() ?? Future.value();
  Future<void> reverse() => _state?._reverseAndWait() ?? Future.value();

  bool get isAnimating => _state?._isAnimating ?? false;
}

/// Core widget: animates [children] one after another using [preset].
///
/// By default Sequencer lays out children in a Column with [crossAxisAlignment]
/// etc. If you need Row convenience, use [SequencedRow].
class Sequencer extends StatefulWidget {
  const Sequencer({
    super.key,
    required this.children,
    this.preset = AnimationPreset.fadeSlideUp,
    this.duration = const Duration(milliseconds: 900),
    this.stagger = const Duration(milliseconds: 120),
    this.initialDelay = Duration.zero,
    this.curve = Curves.easeOutCubic,
    this.controller,
    this.alwaysAnimateOnBuild = true,
    this.wrapEachWith = _defaultWrapper,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.min,
    this.respectReducedMotion = true,
  });

  /// Items to animate in sequence.
  final List<Widget> children;

  /// Preset animation to apply to each child.
  final AnimationPreset preset;

  /// Total duration *per child*.
  final Duration duration;

  /// Gap between each child’s start time.
  final Duration stagger;

  /// Delay before the first child starts.
  final Duration initialDelay;

  /// Curve used for each child animation.
  final Curve curve;

  /// Optional external controller to replay/reverse/forward.
  final SequenceController? controller;

  /// If false, the sequence plays only once; if true, it plays on each rebuild.
  final bool alwaysAnimateOnBuild;

  /// Optional wrapper for child (e.g., padding/semantics).
  final Widget Function(BuildContext, Widget, int) wrapEachWith;

  /// Column layout controls:
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;

  /// If true, skips long animations when platform asks for reduced motion
  /// (keeps quick fade for accessibility).
  final bool respectReducedMotion;

  static Widget _defaultWrapper(BuildContext _, Widget child, int __) => child;

  @override
  State<Sequencer> createState() => _SequencerState();
}

class _SequencerState extends State<Sequencer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ac;
  late Duration _totalSpan;
  bool _isAnimating = false;

  bool get _reducedMotion {
    if (!widget.respectReducedMotion) return false;
    final mq = MediaQuery.maybeOf(context);
    return (mq?.disableAnimations ?? false) ||
        (mq?.accessibleNavigation ?? false);
  }

  @override
  void initState() {
    super.initState();
    final lastStart = widget.stagger * (widget.children.length - 1);
    _totalSpan = widget.initialDelay + lastStart + widget.duration;

    _ac = AnimationController(
      vsync: this,
      duration: _reducedMotion ? const Duration(milliseconds: 250) : _totalSpan,
    );

    widget.controller?._state = this;

    // Play immediately on mount
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ac.forward(from: 0);
    });
  }

  @override
  void didUpdateWidget(covariant Sequencer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lastStart = widget.stagger * (widget.children.length - 1);
    _totalSpan = widget.initialDelay + lastStart + widget.duration;

    final target = _reducedMotion
        ? const Duration(milliseconds: 250)
        : _totalSpan;
    if (_ac.duration != target) {
      _ac.duration = target;
    }

    if (widget.alwaysAnimateOnBuild &&
        (oldWidget.children.length != widget.children.length ||
            oldWidget.preset != widget.preset ||
            oldWidget.duration != widget.duration ||
            oldWidget.stagger != widget.stagger)) {
      _ac.forward(from: 0);
    }
  }

  Future<void> _forwardAndWait() => _driveAndWait(() => _ac.forward());
  Future<void> _replayAndWait() => _driveAndWait(() => _ac.forward(from: 0));
  Future<void> _reverseAndWait() => _driveAndWait(() => _ac.reverse(from: 1));

  Future<void> _driveAndWait(void Function() start) async {
    if (!mounted) return;
    _isAnimating = true;
    final completer = Completer<void>();
    late AnimationStatusListener sub;
    sub = (status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        _ac.removeStatusListener(sub);
        if (!completer.isCompleted) completer.complete();
      }
    };
    _ac.addStatusListener(sub);
    start();
    await completer.future;
    _isAnimating = false;
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final n = widget.children.length;

    for (var i = 0; i < n; i++) {
      final start = widget.initialDelay + widget.stagger * i;
      final end = start + widget.duration;

      final anim = CurvedAnimation(
        parent: _ac,
        curve: Interval(
          (start.inMilliseconds / (_ac.duration?.inMilliseconds ?? 1)).clamp(
            0.0,
            1.0,
          ),
          (end.inMilliseconds / (_ac.duration?.inMilliseconds ?? 1)).clamp(
            0.0,
            1.0,
          ),
          curve: widget.curve,
        ),
      );

      final wrapped = widget.wrapEachWith(context, widget.children[i], i);
      children.add(
        _buildAnimatedChild(child: wrapped, anim: anim, preset: widget.preset),
      );
    }

    return Column(
      mainAxisSize: widget.mainAxisSize,
      mainAxisAlignment: widget.mainAxisAlignment,
      crossAxisAlignment: widget.crossAxisAlignment,
      children: children,
    );
  }

  Widget _buildAnimatedChild({
    required Widget child,
    required Animation<double> anim,
    required AnimationPreset preset,
  }) {
    switch (preset) {
      case AnimationPreset.fade:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Opacity(opacity: anim.value, child: child),
        );

      case AnimationPreset.slideUp:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.translate(
            offset: Offset(0, (1 - anim.value) * 24),
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.slideDown:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.translate(
            offset: Offset(0, (1 - anim.value) * -24),
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.slideLeft:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.translate(
            offset: Offset((1 - anim.value) * 24, 0),
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.slideRight:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.translate(
            offset: Offset((1 - anim.value) * -24, 0),
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.scaleIn:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.scale(
            scale: 0.92 + 0.08 * anim.value,
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.rotateIn:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.rotate(
            angle: (1 - anim.value) * 0.15, // ~8.6 degrees
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.fadeScale:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.scale(
            scale: 0.96 + 0.04 * anim.value,
            child: Opacity(opacity: anim.value, child: child),
          ),
        );

      case AnimationPreset.fadeSlideUp:
        return AnimatedBuilder(
          animation: anim,
          builder: (_, __) => Transform.translate(
            offset: Offset(0, (1 - anim.value) * 20),
            child: Opacity(opacity: anim.value, child: child),
          ),
        );
    }
  }
}

/// Convenience: lays out children in a Row but animates with the same sequence.
class SequencedRow extends StatelessWidget {
  const SequencedRow({
    super.key,
    required this.children,
    this.preset = AnimationPreset.fadeSlideUp,
    this.duration = const Duration(milliseconds: 900),
    this.stagger = const Duration(milliseconds: 120),
    this.initialDelay = Duration.zero,
    this.curve = Curves.easeOutCubic,
    this.controller,
    this.mainAxisSize = MainAxisSize.min,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.wrapEachWith = Sequencer._defaultWrapper,
    this.alwaysAnimateOnBuild = true,
    this.respectReducedMotion = true,
  });

  final List<Widget> children;
  final AnimationPreset preset;
  final Duration duration;
  final Duration stagger;
  final Duration initialDelay;
  final Curve curve;
  final SequenceController? controller;

  final MainAxisSize mainAxisSize;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;

  final Widget Function(BuildContext, Widget, int) wrapEachWith;
  final bool alwaysAnimateOnBuild;
  final bool respectReducedMotion;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: mainAxisSize,
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Expanded(
          child: Sequencer(
            children: children,
            preset: preset,
            duration: duration,
            stagger: stagger,
            initialDelay: initialDelay,
            curve: curve,
            controller: controller,
            wrapEachWith: wrapEachWith,
            alwaysAnimateOnBuild: alwaysAnimateOnBuild,
            respectReducedMotion: respectReducedMotion,
          ),
        ),
      ],
    );
  }
}

/// Navigation helper: reverse the sequence before pushing a route.
/// Also provides a named-route variant and a replace variant.
class SequencerNavigator {
  /// Reverse the sequence, then push [route].
  static Future<T?> reverseThenPush<T>(
    BuildContext context, {
    required SequenceController controller,
    required Route<T> route,
    bool absorbDuringExit = true,
  }) async {
    if (absorbDuringExit) {
      // Optionally, callers can block UI with their own AbsorbPointer.
    }
    await controller.reverse();
    if (!context.mounted) return null;
    return Navigator.of(context).push(route);
  }

  /// Reverse then pushNamed.
  static Future<T?> reverseThenPushNamed<T extends Object?>(
    BuildContext context, {
    required SequenceController controller,
    required String routeName,
    Object? arguments,
  }) async {
    await controller.reverse();
    if (!context.mounted) return null;
    return Navigator.of(context).pushNamed<T>(routeName, arguments: arguments);
  }

  /// Reverse then pushReplacement.
  static Future<T?>
  reverseThenPushReplacement<T extends Object?, TO extends Object?>(
    BuildContext context, {
    required SequenceController controller,
    required Route<T> route,
    TO? result,
  }) async {
    await controller.reverse();
    if (!context.mounted) return null;
    return Navigator.of(context).pushReplacement<T, TO>(route, result: result);
  }
}
