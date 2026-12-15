import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';

/// The filled, rounded input style used by every text field in the app.
///
/// [borderColor] replaces the `field-line` outline to show a field's status
/// (for example, green when a username is available).
InputDecoration appInputDecoration(
  BuildContext context, {
  String? hintText,
  String? errorText,
  String? counterText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  Color? fillColor,
  Color? borderColor,
}) {
  final colors = context.colors;

  final t = context.tokens;

  OutlineInputBorder outline(Color? color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: color == null
          ? BorderSide.none
          : BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hintText,
    hintStyle: context.textStyles.bodyMedium?.copyWith(color: colors.outline),
    errorText: errorText,
    errorMaxLines: 3,
    counterText: counterText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: fillColor ?? colors.surfaceContainerHighest,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpace.s3,
      vertical: 14,
    ),
    // Always a visible 1px edge, 2px accent on focus (WCAG 1.4.11).
    border: outline(borderColor ?? t.fieldLine),
    enabledBorder: outline(borderColor ?? t.fieldLine),
    disabledBorder: outline(null),
    focusedBorder: outline(borderColor ?? t.accent, width: 2),
    errorBorder: outline(colors.error),
    focusedErrorBorder: outline(colors.error, width: 2),
  );
}
