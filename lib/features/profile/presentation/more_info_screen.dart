import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/formatters.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/profile/domain/country.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/presentation/profile_cubit.dart';

/// Read-only account details for a profile: university, programme, location,
/// join date and username history.
///
/// Expects a [ProfileCubit] for the profile to be provided above it.
class MoreInfoScreen extends StatelessWidget {
  const MoreInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'More info'),
            Expanded(
              child: BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) {
                  final profile = state.profile;
                  if (profile != null) {
                    return _InfoList(profile: profile);
                  }
                  if (state.status == ProfileStatus.failure) {
                    return ErrorView(
                      message:
                          state.failure?.message ??
                          "These details didn't load. Check your connection and try again.",
                      onRetry: context.read<ProfileCubit>().load,
                    );
                  }
                  return const LoadingView();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoList extends StatelessWidget {
  const _InfoList({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final university = Universities.byId(profile.universityId);
    final location = profile.location;
    final intake = Intake.tryParse(profile.intake);
    final country = Countries.byCode(profile.countryCode);
    final lastChange = profile.lastUsernameChangeAt;
    final changes = profile.usernameChangeCount;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
      children: [
        const SizedBox(height: AppSpace.s6),
        Center(
          child: ExcludeSemantics(
            child: TiltedAvatar(
              userId: profile.id,
              name: profile.displayName,
              photoUrl: profile.photoUrl,
              color: personColor(
                chosen: profile.profileColor,
                seed: profile.id,
              ),
              size: 100,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        Text(
          profile.displayName,
          style: text.titleSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.s1),
        Text(
          '@${profile.username}',
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.s8),
        if (university != null)
          _InfoRow(
            label: 'University',
            value: university.name,
            icon: Icons.school_outlined,
          ),
        if (profile.programme.isNotEmpty)
          _InfoRow(
            label: 'Program of Study',
            value: profile.programme,
            icon: Icons.menu_book_outlined,
          ),
        if (intake != null)
          _InfoRow(
            label: 'Intake',
            value: intake.label,
            icon: Icons.event_outlined,
          ),
        if (country != null)
          _InfoRow(
            label: 'Country',
            value: '${country.flag}  ${country.name}',
            icon: Icons.public_rounded,
          ),
        if (location != null)
          _InfoRow(
            label: 'Account location',
            value: location,
            icon: Icons.location_on_outlined,
          ),
        _InfoRow(
          label: 'Joined',
          value: formatMonthYear(profile.joinedAt),
          icon: Icons.calendar_today_outlined,
        ),
        _InfoRow(
          label: changes == 1
              ? '1 username change'
              : '$changes username changes',
          value: lastChange == null
              ? 'Never changed'
              : 'Last on ${formatMonthYear(lastChange)}',
          icon: Icons.alternate_email_rounded,
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s5),
      // Read as one item by screen readers: "University, African ...".
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.titleSmall),
                  const SizedBox(height: AppSpace.s1),
                  Text(
                    value,
                    style: text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s2),
            ExcludeSemantics(
              child: Icon(icon, size: 22, color: colors.outline),
            ),
          ],
        ),
      ),
    );
  }
}
