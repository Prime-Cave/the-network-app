import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';

/// A search box with a clear button and, beside it, an add button. Sits at
/// the top of a list section such as Ventures or Clubs.
class SearchAddRow extends StatelessWidget {
  const SearchAddRow({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    required this.addTooltip,
    required this.onAdd,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final String addTooltip;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s3,
        AppSpace.s2,
        AppSpace.s3,
      ),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) {
                return TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  onChanged: onChanged,
                  decoration: appInputDecoration(
                    context,
                    hintText: hintText,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: context.colors.outline,
                    ),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: onClear,
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: AppSpace.s1),
          IconButton.filledTonal(
            onPressed: onAdd,
            tooltip: addTooltip,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

/// A sideways-scrolling row of [SelectableChip]s, one per option.
class ChipFilterRow<T> extends StatelessWidget {
  const ChipFilterRow({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.trailing,
  });

  final List<T> options;
  final T selected;
  final String Function(T option) labelOf;
  final ValueChanged<T> onSelected;

  /// Pinned at the end of the row, outside the scrolling part.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        0,
        AppSpace.s4,
        AppSpace.s3,
      ),
      child: Row(
        children: [
          for (final (index, option) in options.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpace.s2),
            SelectableChip(
              label: labelOf(option),
              selected: option == selected,
              onTap: () => onSelected(option),
            ),
          ],
        ],
      ),
    );
    if (trailing == null) {
      return chips;
    }
    return Row(
      children: [
        Expanded(child: chips),
        Padding(
          padding: const EdgeInsets.only(
            right: AppSpace.s2,
            bottom: AppSpace.s3,
          ),
          child: trailing,
        ),
      ],
    );
  }
}
