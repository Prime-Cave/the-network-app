import 'package:flutter/material.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';

/// The full-width call-to-action button: [AppButton.primary], expanded.
///
/// Pass a null [onPressed] to disable it. While [isLoading] is true the label
/// is replaced by a spinner and taps are ignored.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isDestructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  /// Uses `danger`, for actions such as signing out.
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    return AppButton.primary(
      label: label,
      onPressed: onPressed,
      icon: icon,
      expand: true,
      loading: isLoading,
      destructive: isDestructive,
    );
  }
}
