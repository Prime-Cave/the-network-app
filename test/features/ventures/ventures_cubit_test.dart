import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/ventures_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockVentureRepository repository;
  late VenturesCubit cubit;

  const draft = VentureDraft(
    name: 'Campus Compost',
    type: VentureType.ngo,
    category: 'Energy & Environment',
    description: 'Turns dining-hall food waste into compost.',
  );

  List<String> names() => [for (final v in cubit.state.ventures) v.name];

  setUp(() {
    backend = createBackend();
    repository = MockVentureRepository(backend);
    cubit = VenturesCubit(repository, debounce: Duration.zero);
    addTearDown(cubit.close);
  });

  group('load', () {
    test('starts loading, then lists every venture newest first', () async {
      expect(cubit.state.status, VenturesStatus.loading);

      await cubit.load();

      expect(cubit.state.status, VenturesStatus.loaded);
      expect(names(), [
        'CampusRide',
        'Shola Studio',
        'Girls Who Lead Africa',
        'BuildLog',
      ]);
    });

    test('shows a failure with nothing to fall back on when offline', () async {
      backend.offline = true;

      await cubit.load();

      expect(cubit.state.status, VenturesStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });

    test('recovers on retry', () async {
      backend.offline = true;
      await cubit.load();
      backend.offline = false;

      await cubit.load();

      expect(cubit.state.status, VenturesStatus.loaded);
      expect(cubit.state.ventures, hasLength(4));
    });

    test('a failed refresh keeps the list and reports the failure', () async {
      await cubit.load();
      backend.offline = true;

      await cubit.load();

      expect(cubit.state.status, VenturesStatus.loaded);
      expect(cubit.state.ventures, hasLength(4));
      expect(cubit.state.refreshFailure, isA<NetworkFailure>());
    });
  });

  group('filter and search', () {
    setUp(() => cubit.load());

    test('narrows to one kind and back to all', () async {
      await cubit.typeChanged(VentureType.ngo);
      expect(names(), ['Girls Who Lead Africa']);

      await cubit.typeChanged(VentureType.venture);
      expect(names(), ['CampusRide', 'BuildLog']);

      await cubit.typeChanged(null);
      expect(cubit.state.ventures, hasLength(4));
    });

    test('searches names, sectors and founders after a pause', () async {
      cubit.queryChanged('creative');
      expect(cubit.state.status, VenturesStatus.loading);
      await settle();
      expect(names(), ['Shola Studio']);

      cubit.queryChanged('maria');
      await settle();
      expect(names(), ['Girls Who Lead Africa']);
    });

    test('says when nothing matches', () async {
      cubit.queryChanged('zzz');
      await settle();

      expect(cubit.state.status, VenturesStatus.loaded);
      expect(cubit.state.ventures, isEmpty);
      expect(cubit.state.isFiltered, isTrue);
    });

    test('only the latest search counts', () async {
      cubit
        ..queryChanged('shola')
        ..queryChanged('campus');
      await settle();

      expect(names(), ['CampusRide']);
      expect(cubit.state.query, 'campus');
    });

    test('a failed new filter shows the failure, not the old list', () async {
      backend.offline = true;

      await cubit.typeChanged(VentureType.business);

      expect(cubit.state.status, VenturesStatus.failure);
      expect(cubit.state.ventures, isEmpty);
    });
  });

  group('new ventures', () {
    test('appear at the top straight away', () async {
      await cubit.load();

      await repository.createVenture(draft);
      await settle();

      expect(names().first, 'Campus Compost');
      expect(cubit.state.ventures, hasLength(5));
    });

    test('are left out when they do not match the filter', () async {
      await cubit.load();
      await cubit.typeChanged(VentureType.business);

      await repository.createVenture(draft);
      await settle();

      expect(names(), ['Shola Studio']);
    });
  });
}
