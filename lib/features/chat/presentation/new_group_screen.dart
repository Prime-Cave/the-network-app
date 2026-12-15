import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/person_color.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/chips.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/switch_row.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/requests_cubit.dart';
import 'package:the_network_app/features/people/domain/person.dart';

/// New group (spec F10.5): name with a live initial tile, "Anyone at ALU
/// can find and join", people to add, and "Create group".
///
/// Expects a [CreateGroupCubit] to be provided above it.
class NewGroupScreen extends StatelessWidget {
  const NewGroupScreen({super.key, required this.universityName});

  /// "ALU": from the university list, never hard-coded.
  final String universityName;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CreateGroupCubit, CreateGroupState>(
      listenWhen: (previous, current) =>
          current.failure != null && previous.failure != current.failure,
      listener: (context, state) =>
          showAppToast(context, state.failure!.message),
      builder: (context, state) {
        final created = state.created;
        return Scaffold(
          appBar: const ScreenHeader(title: 'New group'),
          body: created != null && state.status == CreateGroupStatus.created
              ? _Created(group: created, state: state)
              : _Form(state: state, universityName: universityName),
        );
      },
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({required this.state, required this.universityName});

  final CreateGroupState state;
  final String universityName;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final cubit = context.read<CreateGroupCubit>();
    final name = state.name.trim();
    final selectedIds = {for (final m in state.members) m.user.id};

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.s4),
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: name.isEmpty
                            ? t.sunk
                            : personColorFor(name.toLowerCase()),
                        borderRadius: BorderRadius.circular(AppRadius.tile),
                      ),
                      child: Text(
                        name.isEmpty ? '' : name[0].toUpperCase(),
                        style: text.titleLarge?.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s3),
                  Expanded(
                    child: TextField(
                      key: const Key('group-name'),
                      onChanged: cubit.nameChanged,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(groupNameMax),
                      ],
                      decoration: appInputDecoration(
                        context,
                        hintText: 'Group name',
                      ).copyWith(errorText: state.nameError),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s4),
              SwitchRow(
                label: 'Anyone at $universityName can find and join',
                subtitle: state.open
                    ? 'Shows up in Groups and Find'
                    : 'Only people you invite',
                value: state.open,
                onChanged: (open) => cubit.openChanged(open: open),
              ),
              const SizedBox(height: AppSpace.s5),
              Text('Add people', style: text.titleSmall),
              const SizedBox(height: AppSpace.s2),
              if (state.members.isNotEmpty)
                Wrap(
                  spacing: AppSpace.s2,
                  runSpacing: AppSpace.s2,
                  children: [
                    for (final m in state.members)
                      RemovableChip(
                        label: m.user.displayName,
                        onRemove: () => cubit.toggle(m),
                      ),
                  ],
                ),
              const SizedBox(height: AppSpace.s2),
              TextField(
                key: const Key('group-search'),
                onChanged: cubit.search,
                decoration: appInputDecoration(
                  context,
                  hintText: 'Search by name or @username',
                ).copyWith(prefixIcon: const Icon(Icons.search_rounded)),
              ),
              for (final person in state.results)
                _PersonRow(
                  person: person,
                  selected: selectedIds.contains(person.user.id),
                  onTap: () => cubit.toggle(person),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s4),
            child: AppButton.primary(
              label: state.status == CreateGroupStatus.saving
                  ? 'Creating…'
                  : 'Create group',
              expand: true,
              onPressed: state.canCreate ? cubit.create : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.selected,
    required this.onTap,
  });

  final Person person;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final user = person.user;
    return CheckboxListTile(
      value: selected,
      onChanged: (_) => onTap(),
      contentPadding: EdgeInsets.zero,
      secondary: TiltedAvatar(
        userId: user.id,
        name: user.displayName,
        photoUrl: user.photoUrl,
        size: 42,
      ),
      title: Text(user.displayName),
      subtitle: Text('@${user.username}'),
    );
  }
}

class _Created extends StatelessWidget {
  const _Created({required this.group, required this.state});

  final CreatedGroup group;
  final CreateGroupState state;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = context.textStyles;
    final invited = group.invited;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${group.name} is live', style: text.headlineSmall),
          const SizedBox(height: AppSpace.s3),
          Text(
            [
              if (invited == 0)
                'No one invited yet.'
              else
                'You added $invited ${invited == 1 ? 'person' : 'people'}.',
              if (group.open)
                'Anyone can find and join it.'
              else
                'Only people you invite can join.',
              'You are the admin and can add moderators.',
            ].join(' '),
            style: text.bodyLarge?.copyWith(color: t.muted),
          ),
          const Spacer(),
          AppButton.primary(
            label: 'Open the group',
            expand: true,
            onPressed: () => context.pushReplacement(
              Routes.conversation(group.conversationId),
            ),
          ),
        ],
      ),
    );
  }
}
