import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';

/// Sends [bytes] to a one-time upload URL and returns the HTTP status.
typedef UploadTransport = Future<int> Function(Uri url, Uint8List bytes);

/// A [UploadTransport] built on `dart:io`.
UploadTransport dartIoUpload({Duration timeout = const Duration(seconds: 60)}) {
  final client = HttpClient()..connectionTimeout = timeout;
  return (url, bytes) async {
    final request = await client.putUrl(url).timeout(timeout);
    request.headers
      ..set(HttpHeaders.contentTypeHeader, 'application/octet-stream')
      ..contentLength = bytes.length;
    request.add(bytes);
    final response = await request.close().timeout(timeout);
    await response.drain<void>();
    return response.statusCode;
  };
}

/// [MediaRepository] against the API: `POST /media` gives a one-time upload
/// URL for storage, the photo goes straight there, then
/// `POST /media/:id/complete` has the server process it. The app never holds
/// a storage key.
class LiveMediaRepository implements MediaRepository {
  LiveMediaRepository(this._api, {UploadTransport? upload})
    : _upload = upload ?? dartIoUpload();

  /// Matches the server's limit, so a too-big photo fails before uploading.
  static const int maxBytes = 12 * 1024 * 1024;

  final AuthorizedApi _api;
  final UploadTransport _upload;

  @override
  Future<String> uploadPhoto(
    Uint8List bytes, {
    MediaScope scope = MediaScope.public,
  }) async {
    if (bytes.isEmpty) {
      throw const ValidationFailure("That photo couldn't be read.");
    }
    if (bytes.length > maxBytes) {
      throw const ValidationFailure(
        'That photo is too big. Pick one under 12 MB.',
      );
    }
    final created = await _api.post('/media', {'scope': scope.name});
    final map = created is Map ? created : const {};
    final id = map['mediaId'];
    final url = Uri.tryParse(map['uploadUrl'] as String? ?? '');
    if (id is! String || url == null || !url.isScheme('https')) {
      throw const UnexpectedFailure();
    }
    final int status;
    try {
      status = await _upload(url, bytes);
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on HttpException {
      throw const NetworkFailure();
    }
    if (status < 200 || status >= 300) {
      throw const UnexpectedFailure("The photo didn't upload. Try again.");
    }
    await _api.post('/media/${Uri.encodeComponent(id)}/complete');
    return id;
  }
}
