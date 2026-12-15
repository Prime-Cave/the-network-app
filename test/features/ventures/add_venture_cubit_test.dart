import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/add_venture_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late AddVentureCubit cubit;

  final now = DateTime(2026, 11, 11, 12);
  const valid = VentureDraft(
    name: 'Campus Compost',
    type: VentureType.ngo,
    category: 'Energy & Environment',
    description: 'Turns dining-hall food waste into compost.',
    email: 'hi@example.com',
    yearEstablished: '2025',
  );

  Iterable<VentureRecord> mine() =>
      backend.ventures.where((record) => record.ownerId == demoUserId);

  setUp(() {
    backend = createBackend(now: now);
    cubit = AddVentureCubit(MockVentureRepository(backend), clock: () => now);
    addTearDown(cubit.close);
  });

  test('shows no errors before the first save attempt', () {
    cubit.draftChanged(const VentureDraft(name: 'Half'));

    expect(cubit.state.errors, isEmpty);
  });

  test('shows what is missing and saves nothing', () async {
    cubit.draftChanged(const VentureDraft(name: 'Half'));

    await cubit.submit();

    expect(cubit.state.status, AddVentureStatus.editing);
    expect(
      cubit.state.errors.keys,
      containsAll([
        VentureField.type,
        VentureField.category,
        VentureField.description,
      ]),
    );
    expect(mine(), hasLength(1)); // Only the seeded BuildLog.
  });

  test('rejects a year in the future', () async {
    cubit.draftChanged(valid.copyWith(yearEstablished: '2030'));

    await cubit.submit();

    expect(cubit.state.errors.keys, [VentureField.yearEstablished]);
  });

  test('errors clear as the fields are fixed', () async {
    await cubit.submit();
    expect(cubit.state.errors, isNotEmpty);

    cubit.draftChanged(valid);

    expect(cubit.state.errors, isEmpty);
  });

  test('saves the venture and lists it on the profile', () async {
    cubit.draftChanged(valid);

    await cubit.submit();

    expect(cubit.state.status, AddVentureStatus.saved);
    expect(cubit.state.created?.name, 'Campus Compost');
    expect(cubit.state.created?.yearEstablished, 2025);
    expect(mine().map((record) => record.name), contains('Campus Compost'));
    expect(
      backend.profileFor(demoUserId).ventures.map((venture) => venture.name),
      contains('Campus Compost'),
    );
  });

  test('keeps the form and creates nothing when offline', () async {
    cubit.draftChanged(valid);
    backend.offline = true;

    await cubit.submit();

    expect(cubit.state.status, AddVentureStatus.failure);
    expect(cubit.state.failure, isA<NetworkFailure>());
    expect(cubit.state.draft, valid);
    expect(mine(), hasLength(1));
  });
}
