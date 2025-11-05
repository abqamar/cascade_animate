import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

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

class SequenceController {
  _SequencerState? _state;

  Future<void> replay() => _state?._replayAndWait() ?? Future.value();
  Future<void> forward() => _state?._forwardAndWait() ?? Future.value();
  Future<void> reverse() => _state?._reverseAndWait() ?? Future.value();

  bool get isAnimating => _state?._isAnimating ?? false;
}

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

  final List<Widget> children;
  final AnimationPreset preset;
  final Duration duration;
  final Duration stagger;
  final Duration initialDelay;
  final Curve curve;
  final SequenceController? controller;
  final bool alwaysAnimateOnBuild;
  final Widget Function(BuildContext, Widget, int) wrapEachWith;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final bool respectReducedMotion;

  static Widget _defaultWrapper(BuildContext _, Widget child, int __) => child;

  @override
  State<Sequencer> createState() => _SequencerState();
}

class _SequencerState extends State<Sequencer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ac;
  late Duration _totalSpan;
  bool _isAnimating = false;

  bool get _reducedMotionFromPlatform {
    if (!widget.respectReducedMotion) return false;
    final features =
        SchedulerBinding.instance.platformDispatcher.accessibilityFeatures;
    return features.reduceMotion || features.accessibleNavigation;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final lastStart = widget.stagger * (widget.children.length - 1);
    _totalSpan = widget.initialDelay + lastStart + widget.duration;

    final initialDuration = _reducedMotionFromPlatform
        ? const Duration(milliseconds: 250)
        : _totalSpan;

    _ac = AnimationController(vsync: this, duration: initialDuration);

    widget.controller?._state = this;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ac.forward(from: 0);
    });
  }

  @override
  void didChangeAccessibilityFeatures() {
    final target = _reducedMotionFromPlatform
        ? const Duration(milliseconds: 250)
        : _totalSpan;
    if (_ac.duration != target) {
      _ac.duration = target;
    }
    super.didChangeAccessibilityFeatures();
  }

  @override
  void didUpdateWidget(covariant Sequencer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lastStart = widget.stagger * (widget.children.length - 1);
    _totalSpan = widget.initialDelay + lastStart + widget.duration;

    final target = _reducedMotionFromPlatform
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
    WidgetsBinding.instance.removeObserver(this);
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
            angle: (1 - anim.value) * 0.15,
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

class SequencerNavigator {
  static Future<T?> reverseThenPush<T>(
    BuildContext context, {
    required SequenceController controller,
    required Route<T> route,
  }) async {
    await controller.reverse();
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return null;
    await Future.microtask(() {});
    return Navigator.of(context).push(route);
  }

  static Future<T?> reverseThenPushNamed<T extends Object?>(
    BuildContext context, {
    required SequenceController controller,
    required String routeName,
    Object? arguments,
  }) async {
    await controller.reverse();
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return null;
    await Future.microtask(() {});
    return Navigator.of(context).pushNamed<T>(routeName, arguments: arguments);
  }

  static Future<T?>
  reverseThenPushReplacement<T extends Object?, TO extends Object?>(
    BuildContext context, {
    required SequenceController controller,
    required Route<T> route,
    TO? result,
  }) async {
    await controller.reverse();
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return null;
    await Future.microtask(() {});
    return Navigator.of(context).pushReplacement<T, TO>(route, result: result);
  }
}
