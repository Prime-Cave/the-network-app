import 'package:flutter/widgets.dart';
import 'package:the_network_app/core/theme/app_motion.dart';

/// Scales its child to 0.96 while pressed, with the spring curve
/// (spec 3.6 "tap"). Does nothing with reduced motion on.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (widget.enabled && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.of(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? motion.pressScale : 1,
        duration: motion.tap,
        curve: motion.spring,
        child: widget.child,
      ),
    );
  }
}

/// Fades its child in while it rises 16px (spec 3.6 "enter"). Pass [index]
/// to stagger rows and cards. With reduced motion it only fades, quickly.
class EnterAnimation extends StatefulWidget {
  const EnterAnimation({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<EnterAnimation> createState() => _EnterAnimationState();
}

class _EnterAnimationState extends State<EnterAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  AppMotion? _motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motion != null) return;
    final motion = _motion = AppMotion.of(context);
    _controller.duration = motion.enter;
    final delay = motion.stagger * widget.index.clamp(0, 8);
    Future<void>.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = _motion!;
    final rise = CurvedAnimation(parent: _controller, curve: motion.enterCurve);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Opacity(
          opacity: _controller.value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - rise.value) * motion.enterRise),
            child: child,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
