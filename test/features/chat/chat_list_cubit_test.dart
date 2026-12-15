import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/presentation/chat_list_cubit.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';

import '../../helpers.dart';

OutgoingMessage text(String body) =>
    OutgoingMessage(clientId: 'c-${body.hashCode}', text: body);

void main() {
  late MockBackend backend;
  late MockChatRepository repository;
  late ChatListCubit cubit;

  List<String> ids() => [for (final c in cubit.state.conversations) c.id];
  List<String> inTab(ChatTab tab) => [
    for (final c in cubit.state.inTab(tab)) c.id,
  ];

  setUp(() {
    backend = createBackend();
    repository = MockChatRepository(backend);
    cubit = ChatListCubit(repository, pollInterval: null);
    addTearDown(cubit.close);
  });

  test('opens on Favourites and sorts every chat into one tab', () async {
    expect(cubit.state.status, ChatListStatus.loading);
    expect(cubit.state.tab, ChatTab.favourites);

    await cubit.load();

    expect(cubit.state.status, ChatListStatus.loaded);
    expect(inTab(ChatTab.favourites), ['c_kenny']);
    expect(inTab(ChatTab.chats), ['c_maria']);
    // The Nigeria group, then the groups of Hita's two clubs.
    expect(inTab(ChatTab.groups), ['g_ng', 'k_cl_coding', 'k_cl_photo']);
    expect(inTab(ChatTab.archived), isEmpty);
    expect(cubit.state.requestCount, 1);
  });

  test('marks tabs with unread chats, never Archived or muted ones', () async {
    await cubit.load();
    expect(cubit.state.unreadTabs, {ChatTab.chats, ChatTab.groups});

    await cubit.setMuted('c_maria', muted: true);
    expect(cubit.state.unreadTabs, {ChatTab.groups});

    await cubit.setArchived('g_ng', archived: true);
    await cubit.setArchived('k_cl_coding', archived: true);
    expect(cubit.state.unreadTabs, isEmpty);
  });

  test('groups come in sections by kind', () async {
    await cubit.load();

    final sections = cubit.state.groupSections;
    expect(sections.keys, [GroupKind.country, GroupKind.club]);
    expect(
      [for (final c in sections[GroupKind.club]!) c.id],
      ['k_cl_coding', 'k_cl_photo'],
    );
  });

  test('favouriting a group moves it to Favourites, and Undo moves it back '
      '(F10 AC)', () async {
    await cubit.load();

    await cubit.setFavourite('g_ng', favourite: true);
    expect(inTab(ChatTab.favourites), contains('g_ng'));
    expect(inTab(ChatTab.groups), isNot(contains('g_ng')));

    // Undo.
    await cubit.setFavourite('g_ng', favourite: false);
    expect(inTab(ChatTab.groups), contains('g_ng'));
    expect(inTab(ChatTab.favourites), isNot(contains('g_ng')));
  });

  test('archiving a favourite moves it to Archived (F10 AC)', () async {
    await cubit.load();

    await cubit.setArchived('c_kenny', archived: true);

    expect(inTab(ChatTab.archived), ['c_kenny']);
    expect(inTab(ChatTab.favourites), isEmpty);
  });

  test('a change that fails is put back and reported', () async {
    await cubit.load();
    backend.offline = true;

    await cubit.setArchived('c_maria', archived: true);

    expect(inTab(ChatTab.chats), ['c_maria']);
    expect(cubit.state.actionFailure, isA<NetworkFailure>());
  });

  test('shows a failure when offline, then recovers on retry', () async {
    backend.offline = true;
    await cubit.load();
    expect(cubit.state.status, ChatListStatus.failure);
    expect(cubit.state.failure, isA<NetworkFailure>());

    backend.offline = false;
    await cubit.load();
    expect(cubit.state.status, ChatListStatus.loaded);
  });

  test('a failed refresh keeps the list and reports it', () async {
    await cubit.load();
    backend.offline = true;

    await cubit.load();

    expect(cubit.state.status, ChatListStatus.loaded);
    expect(ids(), hasLength(5));
    expect(cubit.state.refreshFailure, isA<NetworkFailure>());
  });

  test('a new message moves its conversation to the top', () async {
    await cubit.load();

    await repository.sendMessage('c_kenny', text('Demo is live!'));
    await settle();

    expect(ids().first, 'c_kenny');
    expect(cubit.state.conversations.first.preview, 'You: Demo is live!');
  });

  test('reading a conversation clears its dot', () async {
    await cubit.load();

    await repository.markRead('c_maria');
    await settle();

    expect(cubit.state.unreadTabs, isNot(contains(ChatTab.chats)));
  });

  test('a message to someone new adds the conversation', () async {
    await cubit.load();
    final kennys = await repository.openDirectConversation('u_kennys');

    await repository.sendMessage(kennys.id, text('Love the posters!'));
    await settle();

    expect(cubit.state.inTab(ChatTab.chats).first.id, kennys.id);
    expect(cubit.state.inTab(ChatTab.chats).first.requestSent, isTrue);
  });

  test('polls for news every interval with no socket', () async {
    final polling = ChatListCubit(
      _Silent(backend),
      pollInterval: const Duration(milliseconds: 20),
    );
    addTearDown(polling.close);
    await polling.load();
    backend.chat.addMessage(
      conversationId: 'c_kenny',
      senderId: 'u_kenny',
      text: 'Ping',
    );

    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(polling.state.conversations.first.id, 'c_kenny');
  });

  test('changing country swaps the group', () async {
    await cubit.load();
    final me = backend.users[demoUserId]!;

    await MockProfileRepository(backend).updateProfile(
      ProfileUpdate(
        username: me.username,
        firstName: me.firstName,
        lastName: me.lastName,
        universityId: me.universityId,
        programme: me.programme,
        bio: me.bio,
        links: me.links,
        countryCode: 'KE',
      ),
    );
    await settle();

    final groups = inTab(ChatTab.groups);
    expect(groups, contains('g_ke'));
    expect(groups, isNot(contains('g_ng')));
    // Club groups do not depend on country.
    expect(groups, containsAll(['k_cl_coding', 'k_cl_photo']));
    expect(groups, hasLength(3));
  });
}

/// The mock repository without its change stream, like the live app
/// before a socket client: only polling brings news.
class _Silent extends MockChatRepository {
  _Silent(super.backend);

  @override
  Stream<void> get updates => const Stream.empty();
}
