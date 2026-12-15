import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Header tagline and the footer that is always visible (spec F12).
const String compassTagline = 'Points you to people. Never talks for you.';
const String compassFooter =
    "Compass is AI and can get things wrong. It can't see your private chats.";
const int compassPerDay = 30;
const int compassTextMax = 1000;

/// Where a request came from; the server uses it to pick a capability.
enum CompassSource {
  compass,
  create,
  chat,
  find;

  String get apiName => name;
}

/// What Compass did with a request.
enum CompassCapability {
  findPeople('find_people'),
  whatsOn('whats_on'),
  draftPost('draft_post'),
  openers('openers'),
  helpWrite('help_write'),
  help('help'),
  refused('refused'),
  crisis('crisis');

  const CompassCapability(this.apiName);

  final String apiName;

  static CompassCapability fromApi(String? name) =>
      values.where((c) => c.apiName == name).firstOrNull ?? help;
}

/// Context sent with a request: the draft for Help me write, the other
/// person for openers.
class CompassRequestContext extends Equatable {
  const CompassRequestContext({
    this.screen = CompassSource.compass,
    this.draft,
    this.intentId,
    this.otherUserId,
  });

  final CompassSource screen;
  final String? draft;
  final String? intentId;
  final String? otherUserId;

  Map<String, Object?> toJson() => {
    'screen': screen.apiName,
    'draft': ?draft,
    'intentId': ?intentId,
    'otherUserId': ?otherUserId,
  };

  @override
  List<Object?> get props => [screen, draft, intentId, otherUserId];
}

/// One piece of a reply, rendered with a native widget.
sealed class CompassBlock extends Equatable {
  const CompassBlock();
}

class CompassText extends CompassBlock {
  const CompassText(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

class CompassPerson extends Equatable {
  const CompassPerson({required this.user, required this.why});

  final UserSummary user;

  /// "Listed Photography and went to the Kigali photowalk".
  final String why;

  @override
  List<Object?> get props => [user, why];
}

class CompassPeople extends CompassBlock {
  const CompassPeople(this.people);

  final List<CompassPerson> people;

  @override
  List<Object?> get props => [people];
}

class CompassEvent extends Equatable {
  const CompassEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.place,
    this.goingCount = 0,
    this.going = false,
    this.postId,
  });

  final String id;
  final String title;
  final DateTime startsAt;
  final String place;
  final int goingCount;
  final bool going;
  final String? postId;

  @override
  List<Object?> get props => [
    id,
    title,
    startsAt,
    place,
    goingCount,
    going,
    postId,
  ];
}

class CompassEvents extends CompassBlock {
  const CompassEvents(this.events);

  final List<CompassEvent> events;

  @override
  List<Object?> get props => [events];
}

/// A post draft the student edits before posting ("Edit and post").
class CompassDraft extends CompassBlock {
  const CompassDraft(this.text, {this.intentId});

  final String text;
  final String? intentId;

  @override
  List<Object?> get props => [text, intentId];
}

/// Suggested first messages; tapping one fills the composer, never sends.
class CompassOpeners extends CompassBlock {
  const CompassOpeners(this.openers);

  final List<String> openers;

  @override
  List<Object?> get props => [openers];
}

class CompassContact extends Equatable {
  const CompassContact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  List<Object?> get props => [label, value];
}

/// Who to contact now, shown with care on crisis language.
class CompassSupport extends CompassBlock {
  const CompassSupport(this.contacts);

  final List<CompassContact> contacts;

  @override
  List<Object?> get props => [contacts];
}

/// One turn of a conversation with Compass.
class CompassTurn extends Equatable {
  const CompassTurn.mine({
    required this.id,
    required String this.text,
    required this.createdAt,
  }) : capability = null,
       blocks = const [];

  const CompassTurn.compass({
    required this.id,
    required CompassCapability this.capability,
    required this.blocks,
    required this.createdAt,
  }) : text = null;

  final String id;

  /// What the student asked; null for Compass's replies.
  final String? text;
  final CompassCapability? capability;
  final List<CompassBlock> blocks;
  final DateTime createdAt;

  bool get isMine => text != null;

  @override
  List<Object?> get props => [id, text, capability, blocks, createdAt];
}
