import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_motion.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_tilt.g.dart';

/// The top card of a deck with two ghost cards tilted behind (spec F6).
/// Drag left or right past a third of the width to throw it; it flies out
/// with a springy turn. The card's own buttons do the same for anyone who
/// can't swipe.
class SwipeDeck extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.cardKey,
    required this.child,
    required this.onSwipeLeft,
    required this.onSwipeRight,
    this.ghosts = 2,
  });

  /// Changes when the top card changes, so the drag resets.
  final Key cardKey;
  final Widget child;
  final VoidCallback onSwipeLeft;
  final VoidCallback onSwipeRight;

  /// How many cards wait behind (0–2).
  final int ghosts;

  @override
  State<SwipeDeck> createState() => _SwipeDeckState();
}

class _SwipeDeckState extends State<SwipeDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Animation<double> _animation = const AlwaysStoppedAnimation(0);
  double _dx = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addListener(() => setState(() => _dx = _animation.value));
  }

  @override
  void didUpdateWidget(SwipeDeck old) {
    super.didUpdateWidget(old);
    if (old.cardKey != widget.cardKey) {
      _controller.stop();
      _dx = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target, {VoidCallback? then}) {
    final motion = context.motion;
    _animation = Tween(
      begin: _dx,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: motion.spring));
    _controller
      ..duration = motion.reduced ? Duration.zero : AppDurations.tap
      ..forward(from: 0).whenComplete(() {
        if (mounted) then?.call();
      });
  }

  void _end(double width) {
    if (_dx.abs() < width / 3) {
      _animateTo(0);
      return;
    }
    final right = _dx > 0;
    _animateTo(
      right ? width * 1.5 : -width * 1.5,
      then: right ? widget.onSwipeRight : widget.onSwipeLeft,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final turn = (_dx / width) * (12 * math.pi / 180);
        Widget ghost(double tilt, double inset) => Positioned.fill(
          left: inset,
          right: inset,
          top: 10,
          bottom: -6,
          child: Transform.rotate(
            angle: tilt * math.pi / 180,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: t.line),
              ),
            ),
          ),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.ghosts >= 2) ghost(AppTilt.ghostBack, 14),
            if (widget.ghosts >= 1) ghost(AppTilt.ghostFront, 6),
            GestureDetector(
              key: widget.cardKey,
              onHorizontalDragUpdate: (d) => setState(() => _dx += d.delta.dx),
              onHorizontalDragEnd: (_) => _end(width),
              child: Transform.translate(
                offset: Offset(_dx, 0),
                child: Transform.rotate(angle: turn, child: widget.child),
              ),
            ),
          ],
        );
      },
    );
  }
}
