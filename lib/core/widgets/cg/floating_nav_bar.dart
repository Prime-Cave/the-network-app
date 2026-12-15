import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/widgets/cg/motion.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';

/// The five tabs (spec 4.2).
enum NavTab { home, people, create, chat, you }

/// Floating pill nav (spec 3.7): inset 20 from the sides, 64 tall, sitting
/// just above the home indicator (12 below the safe area's top edge, at
/// least 12 from the screen edge) so screens get more room, blurred `bar` glass, raised. Icon-only with labels for
/// screen readers. Create is an accent rounded square; You is your face.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.current,
    required this.onTap,
    required this.meId,
    required this.meName,
    this.mePhotoUrl,
    this.meColor,
  });

  final NavTab? current;
  final ValueChanged<NavTab> onTap;
  final String meId;
  final String meName;
  final String? mePhotoUrl;

  /// Your chosen person colour, for the face's fallback.
  final Color? meColor;

  /// Bottom padding scrolling content needs so it can clear the bar.
  static const double scrollPadding = 88;

  /// Gap below the bar: tucked into the home-indicator area on phones that
  /// have one, 12 on phones that don't.
  static double bottomGap(double safeBottom) =>
      safeBottom > 24 ? safeBottom - 12 : 12;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomGap(bottom)),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          shadows: t.shadowRaised,
        ),
        child: ClipPath(
          clipper: const ShapeBorderClipper(shape: StadiumBorder()),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppColors.barBlur,
              sigmaY: AppColors.barBlur,
            ),
            child: Container(
              height: 64,
              color: t.bar,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _item(
                    context,
                    NavTab.home,
                    'Home',
                    Icons.home_outlined,
                    Icons.home_rounded,
                  ),
                  _item(
                    context,
                    NavTab.people,
                    'People',
                    Icons.people_outline_rounded,
                    Icons.people_rounded,
                  ),
                  _CreateButton(onTap: () => onTap(NavTab.create)),
                  _item(
                    context,
                    NavTab.chat,
                    'Chat',
                    Icons.chat_bubble_outline_rounded,
                    Icons.chat_bubble_rounded,
                  ),
                  _NavItem(
                    label: 'You',
                    selected: current == NavTab.you,
                    onTap: () => onTap(NavTab.you),
                    child: TiltedAvatar(
                      userId: meId,
                      name: meName,
                      photoUrl: mePhotoUrl,
                      color: meColor,
                      size: 28,
                      raised: false,
                      ring: current == NavTab.you,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    NavTab tab,
    String label,
    IconData icon,
    IconData selectedIcon,
  ) {
    final t = context.tokens;
    final selected = current == tab;
    return _NavItem(
      label: label,
      selected: selected,
      onTap: () => onTap(tab),
      child: Icon(
        selected ? selectedIcon : icon,
        color: selected ? t.accent : t.text,
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final motion = context.motion;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: motion.tap,
            curve: motion.spring,
            width: 56,
            height: 44,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: selected ? t.accentSoft : Colors.transparent,
              shape: const StadiumBorder(),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CreateButton extends StatelessWidget {
  const _CreateButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: 'Create a post',
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 48,
            height: 44,
            decoration: BoxDecoration(
              color: t.accent,
              borderRadius: BorderRadius.circular(AppRadius.chip),
            ),
            child: Icon(Icons.add_rounded, color: t.onAccent, size: 28),
          ),
        ),
      ),
    );
  }
}
