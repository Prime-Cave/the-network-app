import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';

/// [PhotoPicker] using the system photo picker.
///
/// `requestFullMetadata: false` uses the iOS picker that needs no photo
/// library permission (and so no Info.plist entry), and asks for less. The
/// server strips metadata anyway.
class ImagePhotoPicker implements PhotoPicker {
  ImagePhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pickPhoto({int maxEdge = 2400, int quality = 90}) async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: maxEdge.toDouble(),
      maxHeight: maxEdge.toDouble(),
      imageQuality: quality,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }
}
