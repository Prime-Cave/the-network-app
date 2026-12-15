import 'package:flutter/material.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';

/// One choice in an [AppMenuButton]'s sheet.
class AppMenuItem<T> {
  const AppMenuItem({required this.value, required this.label, this.key});

  final T value;
  final String label;

  /// For tests, on the row in the sheet.
  final Key? key;
}

/// The ••• button (design audit item 13): opens an [AppSheet] of 48px rows
/// instead of a Material popup menu. [onSelected] runs after the sheet
/// closes; dismissing the sheet picks nothing.
class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    super.key,
    required this.tooltip,
    required this.items,
    required this.onSelected,
    this.iconSize = 24,
    this.title,
  });

  final String tooltip;
  final List<AppMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final double iconSize;

  /// Shown at the top of the sheet, when the rows need context.
  final String? title;

  Future<void> _open(BuildContext context) async {
    final picked = await showAppSheet<T>(
      context: context,
      builder: (sheetContext) => AppSheetBody(
        title: title,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, item) in items.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              SheetOption(
                key: item.key,
                label: item.label,
                selected: false,
                onTap: () => Navigator.of(sheetContext).pop(item.value),
              ),
            ],
          ],
        ),
      ),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: () => _open(context),
      icon: Icon(
        Icons.more_horiz_rounded,
        color: context.tokens.muted,
        size: iconSize,
      ),
    );
  }
}
