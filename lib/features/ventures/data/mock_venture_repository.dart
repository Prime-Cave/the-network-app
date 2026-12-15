import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

/// In-memory [VentureRepository].
class MockVentureRepository implements VentureRepository {
  MockVentureRepository(this._backend);

  final MockBackend _backend;

  @override
  Stream<Venture> get ventureUpdates => _backend.ventureUpdates;

  @override
  Future<List<Venture>> getVentures({
    VentureType? type,
    String query = '',
  }) async {
    await _backend.simulateCall();
    _backend.requireCurrentUser();

    final needle = query.trim().toLowerCase();
    final matches = <Venture>[];
    for (final record in _backend.ventures) {
      if (type != null && record.type != type) {
        continue;
      }
      final venture = _backend.ventureFor(record);
      if (needle.isNotEmpty &&
          !venture.name.toLowerCase().contains(needle) &&
          !venture.category.toLowerCase().contains(needle) &&
          !venture.owner.username.toLowerCase().contains(needle) &&
          !venture.owner.displayName.toLowerCase().contains(needle)) {
        continue;
      }
      matches.add(venture);
    }
    matches.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return matches;
  }

  @override
  Future<Venture> getVenture(String ventureId) async {
    await _backend.simulateCall();
    _backend.requireCurrentUser();
    return _backend.ventureFor(_backend.requireVenture(ventureId));
  }

  @override
  Future<Venture> createVenture(VentureDraft draft) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final errors = draft.errors(now: _backend.clock());
    if (errors.isNotEmpty) {
      throw ValidationFailure(errors.values.first);
    }
    final record = _backend.addVenture(me.id, draft);
    return _backend.ventureFor(record);
  }
}
