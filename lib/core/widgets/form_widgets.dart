import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';

/// A form control with its label above it.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.textStyles.labelLarge),
        const SizedBox(height: AppSpace.s2),
        child,
      ],
    );
  }
}

/// A field that opens a bottom sheet to pick one of [options].
///
/// Looks like the app's text fields so forms stay visually consistent.
class SelectField extends StatelessWidget {
  const SelectField({
    super.key,
    required this.title,
    required this.hint,
    required this.options,
    required this.value,
    required this.onChanged,
    this.errorText,
    this.searchable = false,
  });

  /// Heading of the bottom sheet, and the field's accessibility label.
  final String title;
  final String hint;
  final List<String> options;
  final String? value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  /// Adds a search box to the sheet, for long lists such as countries.
  final bool searchable;

  Future<void> _open(BuildContext context) async {
    if (searchable) {
      final selected = await showAppSheet<String>(
        context: context,
        builder: (sheetContext) => _SearchableOptionsSheet(
          title: title,
          options: options,
          value: value,
        ),
      );
      if (selected != null) {
        onChanged(selected);
      }
      return;
    }
    final selected = await showAppSheet<String>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: title,
        child: Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: options.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s2),
            itemBuilder: (_, i) => SheetOption(
              label: options[i],
              selected: options[i] == value,
              onTap: () => Navigator.of(sheetContext).pop(options[i]),
            ),
          ),
        ),
      ),
    );
    if (selected != null) {
      onChanged(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;

    return Semantics(
      button: true,
      label: title,
      value: value ?? hint,
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: ExcludeSemantics(
          child: InputDecorator(
            isEmpty: value == null,
            decoration: appInputDecoration(
              context,
              hintText: hint,
              errorText: errorText,
              suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            child: value == null
                ? null
                : Text(value, style: context.textStyles.bodyMedium),
          ),
        ),
      ),
    );
  }
}

/// A tall sheet with a search box above the options.
class _SearchableOptionsSheet extends StatefulWidget {
  const _SearchableOptionsSheet({
    required this.title,
    required this.options,
    required this.value,
  });

  final String title;
  final List<String> options;
  final String? value;

  @override
  State<_SearchableOptionsSheet> createState() =>
      _SearchableOptionsSheetState();
}

class _SearchableOptionsSheetState extends State<_SearchableOptionsSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final needle = _query.trim().toLowerCase();
    final matches = [
      for (final option in widget.options)
        if (needle.isEmpty || option.toLowerCase().contains(needle)) option,
    ];

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Text(widget.title, style: context.textStyles.titleSmall),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s4),
              child: TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: appInputDecoration(
                  context,
                  hintText: 'Search',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: context.colors.outline,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: matches.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpace.s6),
                      child: Text(
                        'Nothing matches "${_query.trim()}".',
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final option = matches[index];
                        final isSelected = option == widget.value;
                        return AppRow(
                          title: Text(option),
                          selected: isSelected,
                          trailing: isSelected
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onTap: () => Navigator.of(context).pop(option),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A chip that toggles between selected and unselected.
class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
    );

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primary : colors.surfaceContainerHighest,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s4,
              vertical: AppSpace.s3,
            ),
            child: Text(
              label,
              style: context.textStyles.labelLarge?.copyWith(
                color: selected ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
