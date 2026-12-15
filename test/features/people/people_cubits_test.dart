import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/presentation/find_cubit.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/people/presentation/qr_cubits.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockPeopleRepository repository;

  setUp(() {
    backend = createBackend();
    repository = MockPeopleRepository(backend);
  });

  group('IntrosCubit', () {
    test('skip and say hi answer cards in order and log them', () async {
      final cubit = IntrosCubit(repository);
      addTearDown(cubit.close);
      await cubit.load();
      final deck = cubit.state.deck;
      expect(deck.length, greaterThanOrEqualTo(2));
      expect(cubit.state.meetToday, deck.first);

      expect(await cubit.sayHi(deck.first), isTrue);
      expect(cubit.state.deck.first, deck[1]);
      expect(cubit.state.meetToday, isNull, reason: 'answered');
      expect(cubit.state.log, [
        'You said hi to ${deck.first.person.firstName}',
      ]);

      expect(await cubit.skip(deck[1]), isTrue);
      expect(cubit.state.log.last, 'Not today for ${deck[1].person.firstName}');
    });

    test('a failed answer puts the card back with a message', () async {
      final cubit = IntrosCubit(repository);
      addTearDown(cubit.close);
      await cubit.load();
      final first = cubit.state.deck.first;
      backend.offline = true;
      expect(await cubit.skip(first), isFalse);
      expect(cubit.state.deck.first, first);
      expect(cubit.state.message, isNotNull);
      expect(cubit.state.log, isEmpty);
    });

    test('everything answered means today is finished', () async {
      final cubit = IntrosCubit(repository);
      addTearDown(cubit.close);
      await cubit.load();
      for (final intro in cubit.state.deck) {
        await cubit.skip(intro);
      }
      expect(cubit.state.finished, isTrue);
      await cubit.load();
      expect(cubit.state.finished, isTrue, reason: 'answers are kept');
      expect(
        cubit.state.intros.every((i) => i.state == IntroState.skipped),
        isTrue,
      );
    });

    test('Later folds Meet today into a strip', () async {
      final cubit = IntrosCubit(repository);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.later();
      expect(cubit.state.meetTodayLater, isTrue);
      expect(cubit.state.meetToday, isNotNull);
    });
  });

  group('FindCubit', () {
    test('opens on your own intake', () async {
      final cubit = FindCubit(repository, debounce: Duration.zero);
      addTearDown(cubit.close);
      await cubit.start();
      expect(cubit.state.category, PlaceCategory.intake);
      expect(cubit.state.place?.mine, isTrue);
      expect(cubit.state.peopleStatus, LoadStatus.ready);
    });

    test('searches once 2 characters are typed, after the debounce', () async {
      final cubit = FindCubit(
        repository,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(cubit.close);
      cubit.queryChanged('m');
      expect(cubit.state.searching, isFalse);
      cubit.queryChanged('ma');
      expect(cubit.state.searchStatus, LoadStatus.loading);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cubit.state.searchStatus, LoadStatus.ready);
      expect(cubit.state.results.map((p) => p.id), contains('u_maria'));
      cubit.queryChanged('');
      expect(cubit.state.searching, isFalse);
    });

    test('joins an open group from the Clubs tab', () async {
      final cubit = FindCubit(repository);
      addTearDown(cubit.close);
      await cubit.selectCategory(PlaceCategory.club);
      final other = cubit.state.places.firstWhere((p) => !p.mine);
      await cubit.selectPlace(other.id);

      expect(await cubit.joinSelected(), isTrue);

      expect(cubit.state.place?.mine, isTrue);
      final clubId = other.id.substring('club:'.length);
      expect(backend.clubs.isMember(clubId, demoUserId), isTrue);
    });

    test("an event you didn't go to shows the reason, not people", () async {
      final cubit = FindCubit(repository);
      addTearDown(cubit.close);
      await cubit.selectPlace('event:e_study');
      expect(cubit.state.peopleStatus, isNot(LoadStatus.ready));
      expect(cubit.state.people, isEmpty);
    });
  });

  group('QR cubits', () {
    test(
      'my code loads and the scanner resolves it for someone else',
      () async {
        final mine = MyCodeCubit(repository);
        addTearDown(mine.close);
        await mine.load();
        final payload = mine.state.code!.payload;

        backend.currentUserId = 'u_maria';
        final scan = ScanCubit(
          people: repository,
          profiles: MockProfileRepository(backend),
        );
        addTearDown(scan.close);
        expect(await scan.scanned('https://example.com'), isFalse);
        expect(await scan.scanned(payload), isTrue);
        expect(scan.state.status, ScanStatus.found);
        expect(scan.state.person!.person.id, demoUserId);

        await scan.toggleFollow();
        expect(scan.state.person!.following, isTrue);
        expect(backend.following['u_maria'], contains(demoUserId));
      },
    );
  });
}
