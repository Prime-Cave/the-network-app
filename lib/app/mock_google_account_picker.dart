import 'package:flutter/material.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/features/profile/domain/university.dart';

/// Shows a stand-in for Google's account chooser and returns the chosen
/// email, or null if the sheet is dismissed.
///
/// This exists only because the app runs on sample data. A real Google
/// sign-in shows Google's own chooser, and this file can then be deleted.
Future<String?> showMockGoogleAccountPicker(
  GlobalKey<NavigatorState> navigatorKey,
) {
  final context = navigatorKey.currentContext;
  if (context == null) {
    return Future<String?>.value();
  }
  return showAppSheet<String>(
    context: context,
    builder: (sheetContext) => const _AccountSheet(),
  );
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet();

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  final TextEditingController _email = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _useTypedAccount() {
    final error = Validators.schoolEmail(_email.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;

    return SafeArea(
      child: Padding(
        // Keeps the email field above the keyboard.
        padding: EdgeInsets.only(
          left: AppSpace.s5,
          right: AppSpace.s5,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpace.s5,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Choose an account', style: text.titleMedium),
            const SizedBox(height: AppSpace.s1),
            Text(
              'Sample-data stand-in for the Google account chooser.',
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpace.s3),
            AppRow(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Hita Poppa (demo account)'),
              subtitle: const Text(MockBackend.demoEmail),
              onTap: () => Navigator.of(context).pop(MockBackend.demoEmail),
            ),
            const Divider(),
            const SizedBox(height: AppSpace.s3),
            Text('Use another account', style: text.labelLarge),
            const SizedBox(height: AppSpace.s2),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              onSubmitted: (_) => _useTypedAccount(),
              decoration: appInputDecoration(
                context,
                hintText: 'name@${Universities.all.first.emailDomains.first}',
                errorText: _error,
              ),
            ),
            const SizedBox(height: AppSpace.s3),
            AppButton.primary(label: 'Continue', onPressed: _useTypedAccount),
          ],
        ),
      ),
    );
  }
}
