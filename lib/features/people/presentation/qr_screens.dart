import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/theme/tokens/app_radius.g.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';
import 'package:the_network_app/features/people/presentation/qr_cubits.dart';
import 'package:the_network_app/features/people/presentation/widgets/person_face.dart';

/// Whether this build can open the camera to scan.
bool get canScanQr =>
    kIsWeb ||
    defaultTargetPlatform != TargetPlatform.iOS ||
    AppConfig.iosCameraUsageDeclared;

/// The profile's QR button (spec F9): Scan their code / Show my code.
Future<void> showQrSheet(BuildContext context) {
  return showAppSheet<void>(
    context: context,
    builder: (sheet) => AppSheetBody(
      title: 'Add someone in person',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canScanQr) ...[
            SheetOption(
              label: 'Scan their code',
              subtitle: 'Point your camera at their code.',
              selected: false,
              trailing: const Icon(Icons.qr_code_scanner_rounded),
              onTap: () {
                Navigator.of(sheet).pop();
                context.push(Routes.scanCode);
              },
            ),
            const SizedBox(height: 8),
          ],
          SheetOption(
            label: 'Show my code',
            subtitle: 'Let them scan yours.',
            selected: false,
            trailing: const Icon(Icons.qr_code_2_rounded),
            onTap: () {
              Navigator.of(sheet).pop();
              context.push(Routes.myCode);
            },
          ),
        ],
      ),
    ),
  );
}

/// Show my code (spec F9, D-QR). Never shows an email.
class MyCodeScreen extends StatelessWidget {
  const MyCodeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final me = context.select((AuthCubit c) => c.state.userOrNull);
    return Scaffold(
      backgroundColor: t.accent,
      appBar: ScreenHeader(
        title: 'My code',
        background: t.accent,
        foreground: t.onAccent,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Transform.rotate(
                  angle: -2 * math.pi / 180,
                  child: Container(
                    key: const Key('my-code-card'),
                    width: 300,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Column(
                      children: [
                        if (me != null) ...[
                          TiltedAvatar(
                            userId: me.id,
                            name: me.displayName,
                            photoUrl: me.photoUrl,
                            size: 60,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            me.displayName,
                            style: AppText.heading.copyWith(
                              color: Colors.black,
                            ),
                          ),
                          Text(
                            '@${me.username}',
                            style: AppText.meta.copyWith(
                              color: AppColors.violetLight.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        BlocBuilder<MyCodeCubit, MyCodeState>(
                          builder: (context, state) {
                            final code = state.code;
                            if (code == null) {
                              return SizedBox.square(
                                dimension: 220,
                                child: Center(
                                  child: state.message != null
                                      ? Text(
                                          state.message!,
                                          textAlign: TextAlign.center,
                                          style: AppText.meta.copyWith(
                                            color: AppColors.violetLight.muted,
                                          ),
                                        )
                                      : const CircularProgressIndicator(),
                                ),
                              );
                            }
                            return QrImageView(
                              key: const Key('my-qr'),
                              data: code.payload,
                              size: 220,
                              backgroundColor: Colors.white,
                              semanticsLabel: 'Your code',
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Have them open Familiar and tap Scan their code. '
                  'Turn up your screen brightness.',
                  textAlign: TextAlign.center,
                  style: AppText.meta.copyWith(color: t.onAccent),
                ),
                const SizedBox(height: 16),
                if (canScanQr)
                  AppButton.ghost(
                    label: 'Scan a code instead',
                    onAccent: true,
                    onPressed: () => context.pushReplacement(Routes.scanCode),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scan their code (spec F9). Explains the camera before the OS asks.
class ScanCodeScreen extends StatefulWidget {
  const ScanCodeScreen({super.key});

  @override
  State<ScanCodeScreen> createState() => _ScanCodeScreenState();
}

class _ScanCodeScreenState extends State<ScanCodeScreen> {
  bool _cameraOn = false;
  MobileScannerController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null) return;
    final cubit = context.read<ScanCubit>();
    if (!ScanCubit.isOurs(raw) || cubit.state.status != ScanStatus.scanning) {
      return;
    }
    await HapticFeedback.selectionClick();
    await _controller?.stop();
    await cubit.scanned(raw);
    if (!mounted) return;
    await showAppSheet<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: const AppSheetBody(child: ScanResultView()),
      ),
    );
    if (!mounted) return;
    cubit.again();
    await _controller?.start();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: const ScreenHeader(
        title: 'Scan a code',
        background: Colors.black,
        foreground: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _cameraOn
                  ? MobileScanner(
                      controller: _controller,
                      onDetect: _onDetect,
                      errorBuilder: (context, error) => _CameraProblem(
                        denied:
                            error.errorCode ==
                            MobileScannerErrorCode.permissionDenied,
                      ),
                      overlayBuilder: (context, constraints) =>
                          const _Viewfinder(),
                    )
                  : _CameraExplainer(
                      onAllow: () => setState(() {
                        _controller = MobileScannerController(
                          formats: const [BarcodeFormat.qrCode],
                        );
                        _cameraOn = true;
                      }),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Text(
                "Point at someone's code on their profile. "
                'Only students at your university can be added.',
                textAlign: TextAlign.center,
                style: AppText.meta.copyWith(color: t.onAccent),
              ),
            ),
            AppButton.ghost(
              label: 'Show my code instead',
              onAccent: true,
              onPressed: () => context.pushReplacement(Routes.myCode),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _CameraExplainer extends StatelessWidget {
  const _CameraExplainer({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_camera_outlined,
              color: Colors.white,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'The camera is only used to read codes. Nothing is recorded '
              'or saved.',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 20),
            AppButton.primary(
              key: const Key('allow-camera'),
              label: 'Use the camera',
              onPressed: onAllow,
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.denied});

  final bool denied;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          denied
              ? 'Camera access is off. Turn it on for The Network in your '
                    "phone's Settings, then come back."
              : "The camera couldn't start. Try again in a moment.",
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}

/// Four rounded corner marks and a moving scan line.
class _Viewfinder extends StatefulWidget {
  const _Viewfinder();

  @override
  State<_Viewfinder> createState() => _ViewfinderState();
}

class _ViewfinderState extends State<_Viewfinder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _line;

  @override
  void initState() {
    super.initState();
    _line = AnimationController(
      vsync: this,
      // An ambient loop for the scan line, not a UI transition, so it has
      // no motion token; it stops with reduced motion.
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.reduced) {
      _line.stop();
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: SizedBox.square(
          dimension: 240,
          child: AnimatedBuilder(
            animation: _line,
            builder: (context, _) => CustomPaint(
              painter: _ViewfinderPainter(
                line: _line.value,
                color: context.tokens.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({required this.line, required this.color});

  final double line;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final corner = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const l = 36.0;
    const r = 14.0;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, h - l);
    canvas.drawPath(path, corner);
    final y = 12 + (h - 24) * line;
    canvas.drawLine(
      Offset(16, y),
      Offset(w - 16, y),
      Paint()
        ..color = color
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) =>
      old.line != line || old.color != color;
}

/// Who a code belongs to, with Follow and Say hi (spec F9).
class ScanResultView extends StatelessWidget {
  const ScanResultView({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return BlocBuilder<ScanCubit, ScanState>(
      builder: (context, state) {
        final cubit = context.read<ScanCubit>();
        if (state.status == ScanStatus.resolving ||
            state.status == ScanStatus.scanning) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final found = state.person;
        if (state.status == ScanStatus.failed || found == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              state.message ?? "That code didn't work.",
              key: const Key('scan-error'),
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: t.text),
            ),
          );
        }
        final person = found.person;
        final line = [
          '@${person.user.username}',
          if (person.programme.isNotEmpty) person.programme,
          ?found.club,
        ].join(' · ');
        return Column(
          key: const Key('scan-result'),
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonFace(person: person, size: 76),
            const SizedBox(height: 12),
            Text(
              person.user.displayName,
              style: AppText.heading.copyWith(color: t.text),
            ),
            Text(line, style: AppText.meta.copyWith(color: t.muted)),
            const SizedBox(height: 20),
            if (found.isMe)
              Text(
                "That's your own code.",
                style: AppText.body.copyWith(color: t.muted),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: AppButton.quiet(
                      label: 'View profile',
                      expand: true,
                      onPressed: () {
                        Navigator.of(context).maybePop();
                        context.push(Routes.user(person.id));
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton.primary(
                      label: found.following ? 'Following' : 'Follow',
                      expand: true,
                      onPressed: state.followBusy ? null : cubit.toggleFollow,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AppButton.ghost(
                label: 'Say hi',
                onPressed: () {
                  Navigator.of(context).maybePop();
                  context.push(Routes.directChat(person.id));
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A `thenetwork://add/<token>` link opened from outside the app.
class AddByCodeScreen extends StatefulWidget {
  const AddByCodeScreen({super.key, required this.token});

  final String token;

  @override
  State<AddByCodeScreen> createState() => _AddByCodeScreenState();
}

class _AddByCodeScreenState extends State<AddByCodeScreen> {
  @override
  void initState() {
    super.initState();
    context.read<ScanCubit>().scanned(
      '$qrScheme${Uri.decodeComponent(widget.token)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const ScreenHeader(title: 'Add someone in person'),
      body: const Padding(padding: EdgeInsets.all(24), child: ScanResultView()),
    );
  }
}
