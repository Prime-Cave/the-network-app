import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Takes a picture of the app's current screen, for feedback (spec F14).
abstract interface class ScreenCapture {
  /// PNG bytes, or null if nothing could be captured.
  Future<Uint8List?> capture();
}

/// Captures whatever is inside [wrap]: the whole app, wrapped once at the
/// root. Nothing leaves the phone unless the student sends feedback with
/// the switch on.
class BoundaryScreenCapture implements ScreenCapture {
  BoundaryScreenCapture({this.pixelRatio = 1.5});

  /// Enough to read text; keeps the upload small.
  final double pixelRatio;
  final GlobalKey _key = GlobalKey(debugLabel: 'screen-capture');

  Widget wrap(Widget child) => RepaintBoundary(key: _key, child: child);

  @override
  Future<Uint8List?> capture() async {
    // No debugNeedsPaint check: it's debug-only and throws in release
    // builds, which stopped the feedback sheet opening on phones.
    final object = _key.currentContext?.findRenderObject();
    if (object is! RenderRepaintBoundary) return null;
    try {
      final image = await object.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
