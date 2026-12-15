import 'dart:typed_data';

/// Where a photo is kept (spec section 9).
enum MediaScope {
  /// Profile photos, venture logos and post photos.
  public,

  /// Chat photos: only people in the conversation can open them.
  private,
}

/// Uploads photos. The server re-encodes each one to WebP and strips its
/// metadata (location included) before anyone can see it.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class MediaRepository {
  /// Uploads [bytes] and returns the media id to attach to a profile, post
  /// or message.
  Future<String> uploadPhoto(
    Uint8List bytes, {
    MediaScope scope = MediaScope.public,
  });
}

/// Lets the student choose a photo from their library.
abstract interface class PhotoPicker {
  /// The chosen photo, or null if they closed the picker. It is scaled so
  /// its long edge is at most [maxEdge] and re-compressed at [quality].
  Future<Uint8List?> pickPhoto({int maxEdge = 2400, int quality = 90});
}
