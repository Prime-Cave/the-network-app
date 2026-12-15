import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/presentation/share_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late _CountingPosts posts;

  ShareCubit create() {
    final cubit = ShareCubit(
      postId: 'p_6',
      posts: posts,
      chats: MockChatRepository(backend),
      people: MockPeopleRepository(backend),
      newKey: () => 'sheet-key-1',
    );
    addTearDown(cubit.close);
    return cubit;
  }

  int shareMessages() => backend.chat.messages
      .where((m) => m.type == MessageType.postShare && m.postId == 'p_6')
      .length;

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    posts = _CountingPosts(backend);
  });

  test('lists recent chats that are not archived', () async {
    final cubit = create();
    await cubit.load();

    expect(cubit.state.status, ShareStatus.ready);
    expect(cubit.state.recent, isNotEmpty);
    expect(cubit.state.recent.every((t) => t.isChat), isTrue);
  });

  test('search finds people as well as chats', () async {
    final cubit = create();
    await cubit.load();

    await cubit.search('amara');

    expect(cubit.state.shown.map((t) => t.name), contains(startsWith('Amara')));
  });

  test('sends to 3 and says so; Send again sends nothing new', () async {
    final cubit = create();
    await cubit.load();
    final three = cubit.state.recent
        .where((t) => !t.name.contains('·'))
        .take(3)
        .toList();
    for (final t in three) {
      cubit.toggle(t);
    }
    cubit.setNote('Look!');

    expect(await cubit.send(), isTrue);

    expect(shareMessages(), 3);
    expect(
      cubit.state.sentMessage,
      'Sent to ${three.first.shortName} and 2 others',
    );
    expect(posts.keys.single, 'sheet-key-1');

    // A retry (same sheet, same key) makes no duplicates.
    for (final t in three) {
      cubit.toggle(t);
    }
    await cubit.send();
    expect(shareMessages(), 3);
    expect(posts.keys, ['sheet-key-1', 'sheet-key-1']);
  });

  test('a failed target stays picked so Send can retry it', () async {
    final cubit = create();
    await cubit.load();
    cubit
      ..toggle(const ShareTarget.person(id: 'u_kenny', name: 'Kenny Larry'))
      ..toggle(const ShareTarget.person(id: 'u_gone', name: 'Gone User'));

    expect(await cubit.send(), isTrue);

    expect(cubit.state.sentMessage, 'Sent to Kenny');
    expect(cubit.state.selected.single.id, 'u_gone');
    expect(cubit.state.failure, isNotNull);
  });

  test('sentToText reads naturally', () {
    const a = ShareTarget.person(id: 'a', name: 'Maria Lopez');
    const b = ShareTarget.person(id: 'b', name: 'Kenny Larry');
    const c = ShareTarget.chat(id: 'c', name: 'Study pod');
    expect(sentToText([a]), 'Sent to Maria');
    expect(sentToText([a, b]), 'Sent to Maria and Kenny');
    expect(sentToText([a, b, c]), 'Sent to Maria and 2 others');
  });
}

/// Records each share's key.
class _CountingPosts extends MockPostRepository {
  _CountingPosts(super.backend);

  final List<String> keys = [];

  @override
  Future<ShareResult> share(String postId, ShareRequest request) {
    keys.add(request.key);
    return super.share(postId, request);
  }
}
