import 'package:equatable/equatable.dart';

/// How far along a venture is (spec F18).
enum VentureStage {
  idea('Idea'),
  building('Building'),
  pilot('Pilot'),
  launched('Launched'),
  paused('Paused');

  const VentureStage(this.label);

  final String label;

  static VentureStage? fromName(Object? name) {
    for (final stage in values) {
      if (stage.name == name) {
        return stage;
      }
    }
    return null;
  }
}

/// The venture card on a profile (spec F18). One per student in the pilot.
class ProfileVenture extends Equatable {
  const ProfileVenture({
    required this.name,
    required this.stage,
    this.id = '',
    this.oneLiner = '',
    this.logoUrl,
    this.url,
    this.lookingFor = '',
  });

  static const int nameMaxLength = 40;
  static const int oneLinerMaxLength = 80;
  static const int lookingForMaxLength = 80;

  final String id;

  /// At most [nameMaxLength] characters.
  final String name;

  /// At most [oneLinerMaxLength] characters.
  final String oneLiner;
  final VentureStage stage;

  /// Without a logo the card shows the name's initial on a tilted tile.
  final String? logoUrl;
  final String? url;

  /// "a designer, 5 hrs a week". At most [lookingForMaxLength] characters.
  final String lookingFor;

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  /// The first problem with this venture's fields, or null if it can be saved.
  String? get problem {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return 'Give your venture a name.';
    }
    if (trimmed.length > nameMaxLength) {
      return 'Keep the name to $nameMaxLength characters.';
    }
    if (oneLiner.trim().length > oneLinerMaxLength) {
      return 'Keep the one-liner to $oneLinerMaxLength characters.';
    }
    if (lookingFor.trim().length > lookingForMaxLength) {
      return 'Keep "Looking for" to $lookingForMaxLength characters.';
    }
    final link = url?.trim() ?? '';
    if (link.isNotEmpty) {
      final uri = Uri.tryParse(link);
      final ok =
          uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty;
      if (!ok) {
        return 'Use a full link starting with https://';
      }
    }
    return null;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    oneLiner,
    stage,
    logoUrl,
    url,
    lookingFor,
  ];
}
