import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/widgets/venture_card.dart';

/// One venture's page: what it is, its mission, how to reach it and who
/// runs it.
///
/// Expects a [VentureDetailCubit] to be provided above it.
class VentureDetailScreen extends StatelessWidget {
  const VentureDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Venture'),
            Expanded(
              child: BlocConsumer<VentureDetailCubit, VentureDetailState>(
                listenWhen: (previous, current) =>
                    current.venture != null &&
                    current.failure != null &&
                    previous.failure != current.failure,
                listener: (context, state) {
                  final failure = state.failure;
                  if (failure != null) {
                    showAppToast(context, failure.message);
                  }
                },
                builder: (context, state) {
                  final cubit = context.read<VentureDetailCubit>();
                  final venture = state.venture;
                  if (venture != null) {
                    return RefreshIndicator(
                      onRefresh: cubit.load,
                      child: _VentureBody(venture: venture),
                    );
                  }
                  if (state.status == VentureDetailStatus.failure) {
                    return ErrorView(
                      message:
                          state.failure?.message ??
                          "This venture didn't load. Check your connection and try again.",
                      onRetry: cubit.load,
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

class _VentureBody extends StatelessWidget {
  const _VentureBody({required this.venture});

  final Venture venture;

  void _openOwner(BuildContext context, UserSummary owner) {
    final viewerId = context.read<AuthCubit>().state.userOrNull?.id;
    if (owner.id == viewerId) {
      context.go(Routes.me);
    } else {
      context.push(Routes.user(owner.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final muted = text.bodyMedium?.copyWith(color: colors.onSurfaceVariant);
    final year = venture.yearEstablished;
    final website = venture.website;
    final email = venture.email;
    final phone = venture.phone;
    final facts = [
      if (venture.location.isNotEmpty) venture.location,
      if (year != null) 'Since $year',
    ];
    final hasContact =
        website != null ||
        email != null ||
        phone != null ||
        venture.socialLinks.isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s4,
        AppSpace.s8,
      ),
      children: [
        Row(
          children: [
            VentureMark(name: venture.name, size: 64),
            const SizedBox(width: AppSpace.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(venture.name, style: text.titleLarge),
                  ),
                  const SizedBox(height: AppSpace.s1),
                  Text(
                    '${venture.type.label} · ${venture.category}',
                    style: muted,
                  ),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(facts.join(' · '), style: muted),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s5),
        Text(venture.description, style: text.bodyLarge),
        if (venture.mission.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s5),
          _SectionTitle('Mission'),
          Text(venture.mission, style: text.bodyMedium),
        ],
        if (hasContact) ...[
          const SizedBox(height: AppSpace.s5),
          _SectionTitle('Contact'),
          if (website != null)
            _CopyRow(
              icon: Icons.language_rounded,
              label: 'Website',
              value: website,
            ),
          if (email != null)
            _CopyRow(
              icon: Icons.mail_outline_rounded,
              label: 'Email',
              value: email,
            ),
          if (phone != null)
            _CopyRow(icon: Icons.call_outlined, label: 'Phone', value: phone),
          for (final link in venture.socialLinks)
            _CopyRow(icon: Icons.link_rounded, label: 'Link', value: link),
        ],
        const SizedBox(height: AppSpace.s5),
        _SectionTitle('Founder'),
        _OwnerRow(
          owner: venture.owner,
          onTap: () => _openOwner(context, venture.owner),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s2),
      child: Semantics(
        header: true,
        child: Text(title, style: context.textStyles.titleSmall),
      ),
    );
  }
}

/// A contact detail. Tapping copies it, since opening a browser, mail or
/// phone app needs a plugin the project does not include yet.
class _CopyRow extends StatelessWidget {
  const _CopyRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      button: true,
      label: '$label: $value. Double tap to copy.',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.input),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: value));
          if (context.mounted) {
            showAppToast(context, '$label copied');
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colors.onSurfaceVariant),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Text(
                  value,
                  style: context.textStyles.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.copy_rounded, size: 18, color: colors.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerRow extends StatelessWidget {
  const _OwnerRow({required this.owner, required this.onTap});

  final UserSummary owner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;

    return Semantics(
      button: true,
      label: "Open ${owner.displayName}'s profile",
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.input),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
          child: Row(
            children: [
              TiltedAvatar(
                userId: owner.id,
                name: owner.displayName,
                photoUrl: owner.photoUrl,
                size: 42,
              ),
              const SizedBox(width: AppSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(owner.displayName, style: text.titleSmall),
                    Text(
                      '@${owner.username}',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
