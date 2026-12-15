import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/theme/tokens/app_colors.g.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_sheet.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/segmented_tabs.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/feedback/presentation/feedback_sheet.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/settings/domain/app_settings.dart';
import 'package:the_network_app/features/settings/presentation/settings_cubit.dart';

/// Settings (spec F16): appearance, privacy, notifications and sign-out.
/// Every change applies at once; the palette restyles the whole app live.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _deleteCompassHistory(BuildContext context) async {
    final compass = context.read<CompassRepository>();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Delete Compass history?',
      message:
          'Your conversations with Compass are deleted now instead of after '
          '30 days.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await compass.clearHistory();
      if (context.mounted) showAppToast(context, 'Compass history deleted');
    } catch (error) {
      if (context.mounted) showAppToast(context, asFailure(error).message);
    }
  }

  Future<void> _confirmLogOut(BuildContext context) async {
    // Read before the dialog so no BuildContext is used after the await.
    final authCubit = context.read<AuthCubit>();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Sign out?',
      message: "You'll need to sign in again to use Familiar.",
      confirmLabel: 'Sign out',
    );
    if (confirmed) {
      // The router sees the signed-out state and returns to sign-in.
      await authCubit.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SettingsCubit>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Settings'),
            Expanded(
              child: BlocConsumer<SettingsCubit, SettingsState>(
                listenWhen: (previous, current) =>
                    current.failure != null &&
                    previous.failure != current.failure,
                listener: (context, state) {
                  final failure = state.failure;
                  if (failure != null) {
                    showAppToast(context, failure.message);
                  }
                },
                builder: (context, state) {
                  final settings = state.settings;
                  final isModerator =
                      context.read<AuthCubit>().state.userOrNull?.isModerator ??
                      false;
                  return ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s4,
                      vertical: AppSpace.s4,
                    ),
                    children: [
                      const _SectionTitle('Appearance'),
                      _PalettePicker(
                        selected: settings.palette,
                        onChanged: cubit.setPalette,
                      ),
                      const SizedBox(height: AppSpace.s3),
                      SegmentedTabs(
                        key: const Key('theme-mode'),
                        labels: const ['System', 'Light', 'Dark'],
                        selected: ThemeMode.values.indexOf(settings.themeMode),
                        onChanged: (i) =>
                            cubit.setThemeMode(ThemeMode.values[i]),
                      ),
                      const _SectionTitle('Privacy'),
                      SwitchRow(
                        key: const Key('discovery-switch'),
                        label: 'Show me in People and Find',
                        subtitle:
                            'Off: you won’t be suggested to anyone or found '
                            'by search.',
                        value: settings.discoveryOn,
                        onChanged: (on) => cubit.setDiscoveryOn(on: on),
                      ),
                      SwitchRow(
                        label: 'Show chat streaks',
                        value: settings.streaksOn,
                        onChanged: (on) => cubit.setStreaksOn(on: on),
                      ),
                      _WhoCanMessageRow(
                        value: settings.whoCanMessage,
                        onChanged: cubit.setWhoCanMessage,
                      ),
                      AppRow(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.block_outlined),
                        title: const Text('Blocked accounts'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(Routes.blockedAccounts),
                      ),
                      const _SectionTitle('Compass'),
                      SwitchRow(
                        key: const Key('compass-switch'),
                        label: 'Use Compass',
                        subtitle:
                            'Off hides Compass everywhere. Conversations are '
                            'kept 30 days, then deleted.',
                        value: settings.compassOn,
                        onChanged: (on) => cubit.setCompassOn(on: on),
                      ),
                      AppRow(
                        key: const Key('settings-compass-delete'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.delete_outline_rounded),
                        title: const Text('Delete Compass history'),
                        onTap: () => _deleteCompassHistory(context),
                      ),
                      const _SectionTitle('Notifications'),
                      SwitchRow(
                        label: 'Notifications',
                        value: settings.notificationsEnabled,
                        onChanged: (enabled) =>
                            cubit.setNotificationsEnabled(enabled: enabled),
                      ),
                      if (settings.notificationsEnabled) ...[
                        for (final type in NotificationType.switchable)
                          SwitchRow(
                            key: Key('settings-notify-${type.api}'),
                            label: type.settingLabel,
                            value: settings.notificationPrefs.isOn(type),
                            onChanged: (on) =>
                                cubit.setNotificationType(type, on: on),
                          ),
                        SwitchRow(
                          key: const Key('settings-quiet-hours'),
                          label:
                              'Quiet hours '
                              '(${settings.notificationPrefs.quietStart}–'
                              '${settings.notificationPrefs.quietEnd})',
                          subtitle: 'Notifications arrive silently.',
                          value: settings.notificationPrefs.quietHoursOn,
                          onChanged: (on) => cubit.setQuietHours(on: on),
                        ),
                      ],
                      const _SectionTitle('Help'),
                      AppRow(
                        key: const Key('settings-feedback'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.feedback_outlined),
                        title: const Text('Send feedback'),
                        subtitle: const Text(
                          'Something broke, an idea, or a report for '
                          'Student Support',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showFeedbackSheet(context),
                      ),
                      if (isModerator)
                        AppRow(
                          key: const Key('settings-moderation'),
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.shield_outlined),
                          title: const Text('Moderation'),
                          subtitle: const Text(
                            'Reports, feedback and review times',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push(Routes.moderation),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s4),
              child: PrimaryButton(
                label: 'Sign out',
                isDestructive: true,
                onPressed: () => _confirmLogOut(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s5, bottom: AppSpace.s2),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: context.textStyles.labelLarge?.copyWith(
            color: context.tokens.muted,
          ),
        ),
      ),
    );
  }
}

/// Four tiles, each drawn in its own palette so you see it before you pick.
class _PalettePicker extends StatelessWidget {
  const _PalettePicker({required this.selected, required this.onChanged});

  final ColorPalette selected;
  final ValueChanged<ColorPalette> onChanged;

  static String _label(ColorPalette palette) =>
      palette.name[0].toUpperCase() + palette.name.substring(1);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Row(
      children: [
        for (final palette in ColorPalette.values) ...[
          if (palette != ColorPalette.values.first)
            const SizedBox(width: AppSpace.s2),
          Expanded(
            child: _PaletteTile(
              label: _label(palette),
              colors: AppColors.of(palette, brightness),
              selected: palette == selected,
              onTap: () => onChanged(palette),
            ),
          ),
        ],
      ],
    );
  }
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final AppColors colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label palette',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // Grows with large text instead of clipping the name (spec §9).
          constraints: const BoxConstraints(minHeight: 72),
          decoration: BoxDecoration(
            color: colors.bg,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(
              color: selected ? colors.accent : colors.line,
              width: selected ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.all(AppSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Dot(colors.accent),
                  const SizedBox(width: 4),
                  _Dot(colors.accentSoft),
                  const SizedBox(width: 4),
                  _Dot(colors.warm),
                ],
              ),
              const SizedBox(height: AppSpace.s3),
              Text(
                label,
                style: context.textStyles.labelMedium?.copyWith(
                  color: colors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _WhoCanMessageRow extends StatelessWidget {
  const _WhoCanMessageRow({required this.value, required this.onChanged});

  final WhoCanMessage value;
  final ValueChanged<WhoCanMessage> onChanged;

  @override
  Widget build(BuildContext context) {
    final university = universityNameOf(context);
    return AppRow(
      contentPadding: EdgeInsets.zero,
      title: const Text('Who can message me'),
      subtitle: Text(value.labelAt(university)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        final picked = await showAppSheet<WhoCanMessage>(
          context: context,
          builder: (sheetContext) => AppSheetBody(
            title: 'Who can message me',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final who in WhoCanMessage.values) ...[
                  SheetOption(
                    label: who.labelAt(university),
                    selected: who == value,
                    onTap: () => Navigator.of(sheetContext).pop(who),
                  ),
                  const SizedBox(height: AppSpace.s2),
                ],
              ],
            ),
          ),
        );
        if (picked != null) {
          onChanged(picked);
        }
      },
    );
  }
}
