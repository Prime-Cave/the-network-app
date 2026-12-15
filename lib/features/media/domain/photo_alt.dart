/// Photo descriptions: the text alternative for a shared photo (WCAG 1.1.1).
library;

/// The longest photo description the server keeps.
const int photoAltMaxLength = 120;

/// What a screen reader says for a photo: the sharer's description, or who
/// shared it.
String photoLabel(String? alt, String sharedBy) {
  final trimmed = alt?.trim() ?? '';
  return trimmed.isNotEmpty ? trimmed : 'Photo shared by $sharedBy';
}

/// Trims a description like the server does; blank becomes null.
String? cleanPhotoAlt(String? alt) {
  final trimmed = alt?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (trimmed.isEmpty) return null;
  return trimmed.length > photoAltMaxLength
      ? trimmed.substring(0, photoAltMaxLength)
      : trimmed;
}
