import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/presentation/week_cubit.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';

import '../../helpers.dart';

/// "Where are you going this week?": Going on events, joining clubs.
void main() {
  late MockBackend backend;

  WeekCubit create() {
    final cubit = WeekCubit(
      posts: MockPostRepository(backend),
      people: MockPeopleRepository(backend),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  bool going(String eventId) => backend.events
      .require(eventId)
      .attendeeIds
      .contains(MockBackend.demoUserId);

  setUp(() => backend = createBackend(now: DateTime(2026, 11, 11, 12)));

  test("lists this week's events and the open clubs", () async {
    final cubit = create();
    await cubit.start();

    expect(cubit.state.status, WeekStatus.ready);
    expect(cubit.state.events.map((e) => e.id), contains('e_hackathon'));
    expect(
      cubit.state.events.every(
        (e) =>
            !e.startsAt.isBefore(backend.clock()) &&
            e.startsAt.isBefore(backend.clock().add(const Duration(days: 7))),
      ),
      isTrue,
    );
    expect(cubit.state.clubs, isNotEmpty);
    // Events already Going start picked.
    expect(cubit.state.pickedEvents, {
      for (final e in cubit.state.events)
        if (e.going) e.id,
    });
  });

  test('Done marks Going and joins the picked clubs', () async {
    final cubit = create();
    await cubit.start();
    final club = cubit.state.clubs.firstWhere((c) => !c.mine);
    final wasGoing = going('e_hackathon');

    cubit
      ..toggleEvent('e_hackathon')
      ..toggleClub(club.id);
    await cubit.save();

    expect(cubit.state.status, WeekStatus.saved);
    expect(going('e_hackathon'), !wasGoing);
    final clubId = club.id.substring('club:'.length);
    expect(
      backend.clubs.find(clubId)!.members.containsKey(MockBackend.demoUserId),
      isTrue,
    );
  });

  test('nothing changes until Done', () async {
    final cubit = create();
    await cubit.start();
    final wasGoing = going('e_hackathon');

    cubit.toggleEvent('e_hackathon');

    expect(going('e_hackathon'), wasGoing);
  });

  test("a club you're in stays picked", () async {
    final cubit = create();
    await cubit.start();
    final club = cubit.state.clubs.firstWhere(
      (c) => !c.mine,
      orElse: () => fail('needs an open club the student is not in'),
    );
    cubit.toggleClub(club.id);
    await cubit.save();
    await cubit.start();
    final joined = cubit.state.clubs.firstWhere((c) => c.id == club.id);

    expect(joined.mine, isTrue);
    cubit.toggleClub(joined.id);
    expect(cubit.state.clubPicked(joined), isTrue);
  });

  test('offline on Done keeps the picks and says it was not sent', () async {
    final cubit = create();
    await cubit.start();
    final club = cubit.state.clubs.firstWhere((c) => !c.mine);
    cubit.toggleClub(club.id);

    backend.offline = true;
    await cubit.save();

    expect(cubit.state.status, WeekStatus.ready);
    expect(cubit.state.message, WeekCubit.notSaved);
    expect(cubit.state.pickedClubs, {club.id});
  });

  test('a load that fails offers to try again', () async {
    backend.offline = true;
    final cubit = create();
    await cubit.start();

    expect(cubit.state.status, WeekStatus.failure);
  });
}
