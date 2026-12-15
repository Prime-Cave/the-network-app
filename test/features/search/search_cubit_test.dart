import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/search/data/mock_search_repository.dart';
import 'package:the_network_app/features/search/presentation/search_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late SearchCubit cubit;

  List<String> resultNames() {
    return cubit.state.results.map((user) => user.username).toList();
  }

  List<String> recentIds() {
    return cubit.state.recents.map((user) => user.id).toList();
  }

  setUp(() {
    backend = createBackend();
    cubit = SearchCubit(MockSearchRepository(backend), debounce: Duration.zero);
    addTearDown(cubit.close);
  });

  group('searching', () {
    test('finds students by name or username', () async {
      cubit.queryChanged('kenny');
      expect(cubit.state.status, SearchStatus.searching);

      await settle();

      expect(cubit.state.status, SearchStatus.results);
      expect(resultNames(), ['kenny_larry', 'kennyshomes']);
    });

    test('ignores case and surrounding spaces', () async {
      cubit.queryChanged('  MARIA ');
      await settle();

      expect(resultNames(), ['maria_hope']);
    });

    test('never returns the signed-in user', () async {
      cubit.queryChanged('hita');
      await settle();

      expect(cubit.state.status, SearchStatus.results);
      expect(cubit.state.results, isEmpty);
    });

    test('goes back to recents when the query is cleared', () async {
      cubit.queryChanged('kenny');
      await settle();

      cubit.queryChanged('');

      expect(cubit.state.status, SearchStatus.idle);
      expect(cubit.state.results, isEmpty);
    });

    test('only shows results for the latest query', () async {
      cubit.queryChanged('maria');
      cubit.queryChanged('shola');
      await settle();

      expect(cubit.state.query, 'shola');
      expect(resultNames(), ['sholahomes']);
    });

    test('reports a failure when offline and recovers on retry', () async {
      backend.offline = true;
      cubit.queryChanged('kenny');
      await settle();
      expect(cubit.state.status, SearchStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());

      backend.offline = false;
      cubit.retry();
      await settle();

      expect(cubit.state.status, SearchStatus.results);
      expect(resultNames(), isNotEmpty);
    });
  });

  group('recent searches', () {
    test('load from the backend', () async {
      await cubit.loadRecents();

      expect(recentIds(), ['u_maria']);
    });

    test(
      'put the most recently opened student first, without duplicates',
      () async {
        await cubit.loadRecents();
        final kenny = backend.users['u_kenny']!.toSummary();
        final maria = backend.users['u_maria']!.toSummary();

        await cubit.userOpened(kenny);
        expect(recentIds(), ['u_kenny', 'u_maria']);

        await cubit.userOpened(maria);
        expect(recentIds(), ['u_maria', 'u_kenny']);
        expect(backend.recentSearches[demoUserId], ['u_maria', 'u_kenny']);
      },
    );

    test('can be removed one at a time', () async {
      await cubit.loadRecents();

      await cubit.removeRecent('u_maria');

      expect(recentIds(), isEmpty);
      expect(backend.recentSearches[demoUserId], isEmpty);
    });

    test('can be cleared together', () async {
      await cubit.loadRecents();
      await cubit.userOpened(backend.users['u_kenny']!.toSummary());

      await cubit.clearRecents();

      expect(recentIds(), isEmpty);
      expect(backend.recentSearches[demoUserId], isEmpty);
    });

    test('are restored when a change cannot be saved', () async {
      await cubit.loadRecents();
      backend.offline = true;

      await cubit.removeRecent('u_maria');

      expect(recentIds(), ['u_maria']);
      expect(cubit.state.recentsFailure, isA<NetworkFailure>());
    });
  });
}
