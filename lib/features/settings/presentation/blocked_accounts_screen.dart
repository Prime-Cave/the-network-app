import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/cg/app_row.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/confirm_sheet.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/cg/tilted_avatar.dart';
import 'package:the_network_app/core/widgets/state_views.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// The people you've blocked, with Unblock (spec F16).
class BlockedAccountsScreen extends StatefulWidget {
  const BlockedAccountsScreen({super.key});

  @override
  State<BlockedAccountsScreen> createState() => _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState extends State<BlockedAccountsScreen> {
  List<UserSummary>? _people;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final people = await context.read<ProfileRepository>().blockedAccounts();
      if (mounted) {
        setState(() => _people = people);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _failure = asFailure(error));
      }
    }
  }

  Future<void> _unblock(UserSummary person) async {
    final repository = context.read<ProfileRepository>();
    final confirmed = await showConfirmSheet(
      context,
      title: 'Unblock @${person.username}?',
      message:
          'They’ll be able to see your profile and posts and message you '
          'again. They won’t be told.',
      confirmLabel: 'Unblock',
    );
    if (!confirmed) {
      return;
    }
    try {
      await repository.unblock(person.id);
      if (mounted) {
        setState(() => _people = [..._people!]..remove(person));
      }
    } catch (error) {
      if (mounted) {
        showAppToast(context, asFailure(error).message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    final failure = _failure;
    final Widget body;
    if (failure != null) {
      body = ErrorView(message: failure.message, onRetry: _load);
    } else if (people == null) {
      body = const LoadingView();
    } else if (people.isEmpty) {
      body = const EmptyView(
        icon: Icons.block_outlined,
        message: 'You haven’t blocked anyone.',
      );
    } else {
      body = ListView(
        children: [
          for (final person in people)
            AppRow(
              leading: ExcludeSemantics(
                child: TiltedAvatar(
                  userId: person.id,
                  name: person.displayName,
                  photoUrl: person.photoUrl,
                  size: 42,
                  tiltIndex: people.indexOf(person),
                ),
              ),
              title: Text(person.displayName),
              subtitle: Text('@${person.username}'),
              trailing: AppButton.ghost(
                label: 'Unblock',
                onPressed: () => _unblock(person),
              ),
            ),
        ],
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Blocked accounts'),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
