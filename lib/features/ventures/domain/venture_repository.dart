import 'package:the_network_app/features/ventures/domain/venture.dart';

/// Reads and creates student ventures, NGOs and businesses.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class VentureRepository {
  /// Emits every venture as it is created, so lists can show it straight away.
  Stream<Venture> get ventureUpdates;

  /// Newest first. [type] narrows to one kind; [query] matches the name,
  /// category or owner, ignoring case.
  Future<List<Venture>> getVentures({VentureType? type, String query = ''});

  Future<Venture> getVenture(String ventureId);

  /// Creates a venture owned by the signed-in user.
  Future<Venture> createVenture(VentureDraft draft);
}
