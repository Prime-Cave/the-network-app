import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/data/mock_event_repository.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/events/presentation/add_event_cubit.dart';
import 'package:the_network_app/features/events/presentation/event_detail_cubit.dart';
import 'package:the_network_app/features/events/presentation/events_cubit.dart';

import '../../helpers.dart';

/// Thursday 12 November 2026, noon.
final DateTime now = DateTime(2026, 11, 12, 12);

void main() {
  late MockBackend backend;
  late MockEventRepository repository;

  setUp(() {
    backend = createBackend(now: now);
    repository = MockEventRepository(backend);
  });

  group('repository', () {
    test('upcoming lists open events, soonest first', () async {
      final events = await repository.getEvents();

      expect(
        [for (final e in events) e.id],
        ['e_study', 'e_jollof', 'e_workshop', 'e_hackathon', 'e_buildlog'],
      );
      expect(events.first.status, EventStatus.ongoing);
      expect(events[1].isFull, isTrue);
    });

    test('going, hosting and past', () async {
      Future<List<String>> ids(EventScope scope) async => [
        for (final e in await repository.getEvents(scope: scope)) e.id,
      ];

      expect(await ids(EventScope.going), ['e_workshop']);
      expect(await ids(EventScope.hosting), ['e_buildlog']);
      expect(await ids(EventScope.past), ['e_careers', 'e_mixer']);
    });

    test('status follows the clock', () async {
      var time = now;
      final clocked = MockBackend(latency: Duration.zero, clock: () => time)
        ..currentUserId = demoUserId;
      addTearDown(clocked.dispose);
      final events = MockEventRepository(clocked);

      expect((await events.getEvent('e_study')).status, EventStatus.ongoing);
      time = now.add(const Duration(hours: 3));
      expect((await events.getEvent('e_study')).status, EventStatus.completed);
    });

    test('an event without an end time lasts two hours', () async {
      var time = now;
      final clocked = MockBackend(latency: Duration.zero, clock: () => time)
        ..currentUserId = demoUserId;
      addTearDown(clocked.dispose);
      final events = MockEventRepository(clocked);
      final start = (await events.getEvent('e_buildlog')).startTime;

      time = start.add(const Duration(hours: 1, minutes: 59));
      expect((await events.getEvent('e_buildlog')).status, EventStatus.ongoing);
      time = start.add(const Duration(hours: 2));
      expect(
        (await events.getEvent('e_buildlog')).status,
        EventStatus.completed,
      );
    });

    test('going and taking it back', () async {
      final going = await repository.rsvp('e_hackathon');
      expect(going.isGoing, isTrue);
      expect(going.attendeeCount, 3);

      final notGoing = await repository.cancelRsvp('e_hackathon');
      expect(notGoing.isGoing, isFalse);
      expect(notGoing.attendeeCount, 2);
    });

    test('a full, cancelled, ended or own event cannot be joined', () async {
      // Hita was going to the cancelled and the ended event; take those
      // places back so the refusal is what is tested.
      await repository.cancelRsvp('e_careers');
      await repository.cancelRsvp('e_mixer');

      expect(repository.rsvp('e_jollof'), throwsA(isA<ValidationFailure>()));
      expect(repository.rsvp('e_careers'), throwsA(isA<ValidationFailure>()));
      expect(repository.rsvp('e_mixer'), throwsA(isA<ValidationFailure>()));
      expect(repository.rsvp('e_buildlog'), throwsA(isA<ValidationFailure>()));
    });

    test('a seat freed in a full event can be taken', () async {
      backend.currentUserId = 'u_kenny';
      await repository.cancelRsvp('e_jollof');
      backend.currentUserId = demoUserId;

      final event = await repository.rsvp('e_jollof');
      expect(event.isGoing, isTrue);
      expect(event.isFull, isTrue);
    });

    test('only the host can cancel, and everyone sees it', () async {
      expect(
        repository.cancelEvent('e_hackathon'),
        throwsA(isA<ValidationFailure>()),
      );

      final cancelled = await repository.cancelEvent('e_buildlog');
      expect(cancelled.status, EventStatus.cancelled);

      backend.currentUserId = 'u_kenny';
      final seenByKenny = await repository.getEvent('e_buildlog');
      expect(seenByKenny.status, EventStatus.cancelled);
      expect([
        for (final e in await repository.getEvents()) e.id,
      ], isNot(contains('e_buildlog')));
    });

    test('comments come oldest first; new ones are trimmed', () async {
      final comments = await repository.getComments('e_hackathon');
      expect([for (final c in comments) c.author.id], ['u_shola', 'u_maria']);

      final mine = await repository.addComment('e_hackathon', '  Count me in ');
      expect(mine.content, 'Count me in');
      expect(mine.isMine, isTrue);
      expect((await repository.getEvent('e_hackathon')).commentCount, 3);
    });

    test('rejects empty comments', () async {
      expect(
        repository.addComment('e_hackathon', '   '),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('creating checks the draft and stores the host', () async {
      final draft = EventDraft(
        title: 'Board games',
        description: 'Bring a game.',
        location: 'Common room',
        startTime: now.add(const Duration(days: 1)),
        capacity: '12',
      );

      final event = await repository.createEvent(draft);
      expect(event.isHostedByMe, isTrue);
      expect(event.capacity, 12);
      expect(event.status, EventStatus.upcoming);

      expect(
        repository.createEvent(draft.copyWith(startTime: now)),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('fails when offline', () async {
      backend.offline = true;
      expect(repository.getEvents(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('EventDraft', () {
    test('needs a future start, an end after it and a sane capacity', () {
      final draft = EventDraft(
        title: 'A',
        description: 'B',
        location: 'C',
        startTime: now.add(const Duration(hours: 1)),
      );
      expect(draft.errors(now: now), isEmpty);
      expect(draft.copyWith(endTime: () => now).errors(now: now).keys, [
        EventField.end,
      ]);
      expect(draft.copyWith(capacity: '0').errors(now: now).keys, [
        EventField.capacity,
      ]);
      expect(const EventDraft().errors(now: now).keys, [
        EventField.title,
        EventField.description,
        EventField.location,
        EventField.start,
      ]);
    });
  });

  group('EventsCubit', () {
    late EventsCubit cubit;

    setUp(() {
      cubit = EventsCubit(repository);
      addTearDown(cubit.close);
    });

    List<String> ids() => [for (final e in cubit.state.events) e.id];

    test('loads upcoming events and switches scope', () async {
      await cubit.load();
      expect(cubit.state.status, EventsStatus.loaded);
      expect(ids(), hasLength(5));

      await cubit.scopeChanged(EventScope.past);
      expect(ids(), ['e_careers', 'e_mixer']);
    });

    test('shows a failure when offline, then recovers on retry', () async {
      backend.offline = true;
      await cubit.load();
      expect(cubit.state.status, EventsStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());

      backend.offline = false;
      await cubit.load();
      expect(cubit.state.status, EventsStatus.loaded);
    });

    test('a failed refresh keeps the list and reports it', () async {
      await cubit.load();
      backend.offline = true;
      await cubit.load();

      expect(ids(), hasLength(5));
      expect(cubit.state.refreshFailure, isA<NetworkFailure>());
    });

    test('going to an event adds it to "Going"', () async {
      await cubit.scopeChanged(EventScope.going);
      await repository.rsvp('e_hackathon');
      await settle();

      expect(ids(), ['e_workshop', 'e_hackathon']);
    });

    test('a cancelled event leaves "Upcoming"', () async {
      await cubit.load();
      await repository.cancelEvent('e_buildlog');
      await settle();

      expect(ids(), isNot(contains('e_buildlog')));
    });

    test('a new event appears in date order', () async {
      await cubit.load();
      await repository.createEvent(
        EventDraft(
          title: 'Lunch',
          description: 'Food.',
          location: 'Cafe',
          startTime: now.add(const Duration(hours: 3)),
        ),
      );
      await settle();

      expect(cubit.state.events[1].title, 'Lunch');
    });
  });

  group('EventDetailCubit', () {
    EventDetailCubit open(String eventId) {
      final cubit = EventDetailCubit(
        repository: repository,
        eventId: eventId,
        me: backend.requireUser(demoUserId).toSummary(),
        clock: () => now,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('loads the event and its comments', () async {
      final cubit = open('e_hackathon');
      await cubit.load();

      expect(cubit.state.status, EventDetailStatus.loaded);
      expect(cubit.state.event!.title, 'Spring hackathon kickoff');
      expect(cubit.state.comments, hasLength(2));
    });

    test('an unknown event fails to load', () async {
      final cubit = open('nope');
      await cubit.load();
      expect(cubit.state.status, EventDetailStatus.failure);
    });

    test('a failed refresh keeps the page', () async {
      final cubit = open('e_hackathon');
      await cubit.load();
      backend.offline = true;
      await cubit.load();

      expect(cubit.state.status, EventDetailStatus.loaded);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });

    test('going shows at once', () async {
      final cubit = open('e_hackathon');
      await cubit.load();
      final states = <EventDetailState>[];
      final subscription = cubit.stream.listen(states.add);
      addTearDown(subscription.cancel);

      await cubit.toggleGoing();

      expect(states.first.event!.isGoing, isTrue);
      expect(cubit.state.event!.isGoing, isTrue);
      expect(cubit.state.event!.attendeeCount, 3);
    });

    test('a failed RSVP is undone and reported', () async {
      final cubit = open('e_hackathon');
      await cubit.load();
      final before = cubit.state.event;
      backend.offline = true;

      await cubit.toggleGoing();

      expect(cubit.state.event, before);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('giving up a place in a full event, and failing to', () async {
      final cubit = open('e_workshop');
      await cubit.load();
      backend.offline = true;
      await cubit.toggleGoing();
      expect(cubit.state.event!.isGoing, isTrue);
      expect(cubit.state.event!.attendeeCount, 3);

      backend.offline = false;
      await cubit.toggleGoing();
      expect(cubit.state.event!.isGoing, isFalse);
      expect(cubit.state.event!.isFull, isFalse);
    });

    test('a full event cannot be joined', () async {
      final cubit = open('e_jollof');
      await cubit.load();
      await cubit.toggleGoing();

      expect(cubit.state.event!.isGoing, isFalse);
    });

    test('the host cancels for everyone', () async {
      final cubit = open('e_buildlog');
      await cubit.load();
      await cubit.cancelEvent();

      expect(cubit.state.event!.status, EventStatus.cancelled);
      expect(cubit.state.isCancelling, isFalse);
    });

    test('a failed cancel leaves the event as it was', () async {
      final cubit = open('e_buildlog');
      await cubit.load();
      backend.offline = true;
      await cubit.cancelEvent();

      expect(cubit.state.event!.status, EventStatus.upcoming);
      expect(cubit.state.isCancelling, isFalse);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('a comment shows at once and is then saved', () async {
      final cubit = open('e_hackathon');
      await cubit.load();
      final states = <EventDetailState>[];
      final subscription = cubit.stream.listen(states.add);
      addTearDown(subscription.cancel);

      final posted = await cubit.addComment('Count me in');

      expect(posted, isTrue);
      expect(states.first.comments.last.isPending, isTrue);
      expect(cubit.state.comments.last.isPending, isFalse);
      expect(cubit.state.comments.last.content, 'Count me in');
      await settle();
      expect(cubit.state.event!.commentCount, 3);
    });

    test('a failed comment is taken off and reported', () async {
      final cubit = open('e_hackathon');
      await cubit.load();
      backend.offline = true;

      final posted = await cubit.addComment('Count me in');

      expect(posted, isFalse);
      expect(cubit.state.comments, hasLength(2));
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });

    test('an empty comment is not sent', () async {
      final cubit = open('e_hackathon');
      await cubit.load();

      expect(await cubit.addComment('  '), isFalse);
      expect(cubit.state.actionFailure, isA<ValidationFailure>());
    });
  });

  group('AddEventCubit', () {
    late AddEventCubit cubit;

    setUp(() {
      cubit = AddEventCubit(repository, clock: () => now);
      addTearDown(cubit.close);
    });

    test('shows what is missing and does not save', () async {
      await cubit.submit();
      expect(cubit.state.status, AddEventStatus.editing);
      expect(cubit.state.errors, isNotEmpty);
    });

    test('day and times combine into the start and end', () {
      cubit
        ..dayChanged(DateTime(2026, 11, 20))
        ..startTimeChanged(9, 30)
        ..endTimeChanged((hour: 11, minute: 0));

      expect(cubit.state.draft.startTime, DateTime(2026, 11, 20, 9, 30));
      expect(cubit.state.draft.endTime, DateTime(2026, 11, 20, 11));

      cubit.dayChanged(DateTime(2026, 11, 21));
      expect(cubit.state.draft.startTime, DateTime(2026, 11, 21, 9, 30));
      expect(cubit.state.draft.endTime, DateTime(2026, 11, 21, 11));

      cubit.endTimeChanged(null);
      expect(cubit.state.draft.endTime, isNull);
    });

    EventDraft valid() => EventDraft(
      title: 'Board games',
      description: 'Bring a game.',
      location: 'Common room',
      startTime: now.add(const Duration(days: 1)),
    );

    test('saves a valid event', () async {
      cubit.draftChanged(valid());
      await cubit.submit();

      expect(cubit.state.status, AddEventStatus.saved);
      expect(cubit.state.created!.isHostedByMe, isTrue);
    });

    test('reports being offline and keeps the draft', () async {
      cubit.draftChanged(valid());
      backend.offline = true;
      await cubit.submit();

      expect(cubit.state.status, AddEventStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
      expect(cubit.state.draft, valid());
    });
  });
}
