import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';

/// The one feedback pattern (spec 3.7): an inverted pill 94px above the
/// bottom so it clears the nav, gone after 4 seconds. Confirms a reversible
/// action with Undo, or says briefly what went wrong. Screen readers hear
/// it as it appears.
void showAppToast(
  BuildContext context,
  String message, {
  VoidCallback? onUndo,
  String undoLabel = 'Undo',
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  // Android reads the live region; VoiceOver needs telling.
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }
  _current?.remove();
  late final OverlayEntry entry;
  void close() {
    if (_current == entry) _current = null;
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (context) => _ToastHost(
      duration: duration,
      onTimeout: close,
      child: Positioned(
        left: 16,
        right: 16,
        bottom: 94 + MediaQuery.paddingOf(context).bottom,
        // Without Undo there's nothing to press, so taps reach what's under.
        child: IgnorePointer(
          ignoring: onUndo == null,
          child: SafeArea(
            top: false,
            child: Center(
              child: AppToast(
                message: message,
                undoLabel: undoLabel,
                onUndo: onUndo == null
                    ? null
                    : () {
                        close();
                        onUndo();
                      },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

OverlayEntry? _current;

/// Owns the dismiss timer, so it ends with the toast (or the app) rather
/// than firing after either is gone.
class _ToastHost extends StatefulWidget {
  const _ToastHost({
    required this.duration,
    required this.onTimeout,
    required this.child,
  });

  final Duration duration;
  final VoidCallback onTimeout;
  final Widget child;

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost> {
  late final Timer _timer = Timer(widget.duration, widget.onTimeout);

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The toast pill itself, for layouts and tests.
class AppToast extends StatelessWidget {
  const AppToast({
    super.key,
    required this.message,
    this.onUndo,
    this.undoLabel = 'Undo',
  });

  final String message;
  final VoidCallback? onUndo;

  /// The action's label: "Undo", or "Open chats" after a share.
  final String undoLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: t.text,
        shape: const StadiumBorder(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 4, onUndo == null ? 20 : 4, 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    message,
                    style: AppText.bodyStrong.copyWith(color: t.bg),
                  ),
                ),
                if (onUndo != null)
                  TextButton(
                    onPressed: onUndo,
                    style: TextButton.styleFrom(
                      foregroundColor: t.accentSoft,
                      minimumSize: const Size(48, 44),
                    ),
                    child: Text(undoLabel),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
