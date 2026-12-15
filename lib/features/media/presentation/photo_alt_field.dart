import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';

/// "Describe this photo": the optional text alternative for an attached
/// photo (WCAG 1.1.1), up to [photoAltMaxLength] characters. Used in Create
/// and when sending a photo in chat.
class PhotoAltField extends StatelessWidget {
  const PhotoAltField({
    super.key,
    required this.controller,
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Merged so a screen reader reads the label with the field.
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Describe this photo',
            style: AppText.bodyStrong.copyWith(color: t.text),
          ),
          const SizedBox(height: AppSpace.s1),
          TextField(
            controller: controller,
            onChanged: onChanged,
            autofocus: autofocus,
            maxLength: photoAltMaxLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 3,
            decoration: appInputDecoration(
              context,
              hintText: 'Optional. Read aloud to people using screen readers.',
            ),
          ),
        ],
      ),
    );
  }
}

/// Before a chat photo goes: a preview, "Describe this photo" and Send.
/// Returns the description ('' when left blank), or null if dismissed.
Future<String?> showPhotoSendSheet(BuildContext context, Uint8List bytes) {
  return showAppSheet<String>(
    context: context,
    builder: (context) => _PhotoSendSheet(bytes: bytes),
  );
}

class _PhotoSendSheet extends StatefulWidget {
  const _PhotoSendSheet({required this.bytes});

  final Uint8List bytes;

  @override
  State<_PhotoSendSheet> createState() => _PhotoSendSheetState();
}

class _PhotoSendSheetState extends State<_PhotoSendSheet> {
  final _alt = TextEditingController();

  @override
  void dispose() {
    _alt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AppSheetBody(
      title: 'Send photo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: Image.memory(
                  widget.bytes,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      Container(width: 200, height: 150, color: t.sunk),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          PhotoAltField(key: const Key('photo-send-alt'), controller: _alt),
          const SizedBox(height: AppSpace.s2),
          AppButton.primary(
            key: const Key('photo-send'),
            label: 'Send photo',
            onPressed: () => Navigator.of(context).pop(_alt.text),
          ),
        ],
      ),
    );
  }
}
