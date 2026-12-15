import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/data/mock_venture_repository.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/venture_detail_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;

  VentureDetailCubit cubitFor(String ventureId) {
    final cubit = VentureDetailCubit(
      repository: MockVentureRepository(backend),
      ventureId: ventureId,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() => backend = createBackend());

  test('loads the venture with its founder', () async {
    final cubit = cubitFor('v_girls_lead');
    expect(cubit.state.status, VentureDetailStatus.loading);

    await cubit.load();

    final venture = cubit.state.venture!;
    expect(cubit.state.status, VentureDetailStatus.loaded);
    expect(venture.name, 'Girls Who Lead Africa');
    expect(venture.type, VentureType.ngo);
    expect(venture.owner.id, 'u_maria');
    expect(venture.email, 'hello@example.com');
  });

  test('reports a venture that does not exist', () async {
    final cubit = cubitFor('v_missing');

    await cubit.load();

    expect(cubit.state.status, VentureDetailStatus.failure);
    expect(cubit.state.failure, isA<NotFoundFailure>());
  });

  test('shows a failure when offline, then recovers on retry', () async {
    final cubit = cubitFor('v_buildlog');
    backend.offline = true;

    await cubit.load();
    expect(cubit.state.status, VentureDetailStatus.failure);
    expect(cubit.state.failure, isA<NetworkFailure>());

    backend.offline = false;
    await cubit.load();
    expect(cubit.state.venture?.name, 'BuildLog');
  });

  test('a failed refresh keeps the page', () async {
    final cubit = cubitFor('v_buildlog');
    await cubit.load();
    backend.offline = true;

    await cubit.load();

    expect(cubit.state.status, VentureDetailStatus.loaded);
    expect(cubit.state.venture?.name, 'BuildLog');
    expect(cubit.state.failure, isA<NetworkFailure>());
  });
}
