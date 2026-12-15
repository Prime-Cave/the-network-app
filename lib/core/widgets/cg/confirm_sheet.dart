import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_text.g.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';

/// Asks the student to confirm something hard to undo, as a sheet (design
/// audit item 13): a title, one line on what happens, then a quiet Cancel
/// beside the primary verb. Resolves to true only when they tap
/// [confirmLabel]; dismissing the sheet counts as Cancel.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final confirmed = await showAppSheet<bool>(
    context: context,
    builder: (sheetContext) {
      final t = sheetContext.tokens;
      return AppSheetBody(
        title: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message, style: AppText.body.copyWith(color: t.muted)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: AppButton.quiet(
                    label: cancelLabel,
                    expand: true,
                    inSheet: true,
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton.primary(
                    label: confirmLabel,
                    expand: true,
                    inSheet: true,
                    destructive: destructive,
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return confirmed ?? false;
}
