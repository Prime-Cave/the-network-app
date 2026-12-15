import 'dart:typed_data';

import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';

/// In-memory [MediaRepository]: keeps nothing but the size.
class MockMediaRepository implements MediaRepository {
  MockMediaRepository(this._backend);

  final MockBackend _backend;
  int _count = 0;

  @override
  Future<String> uploadPhoto(
    Uint8List bytes, {
    MediaScope scope = MediaScope.public,
  }) async {
    await _backend.simulateCall();
    if (bytes.isEmpty) {
      throw const ValidationFailure("That photo couldn't be read.");
    }
    _count += 1;
    return 'm_${scope.name}_$_count';
  }
}
