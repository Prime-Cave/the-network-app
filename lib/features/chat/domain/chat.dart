import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

enum ConversationKind {
  /// Two students.
  direct,

  /// Many students: an intake, a country, a club or a group someone made.
  group,
}

/// The chat list's tabs (spec F10.1), in order.
enum ChatTab {
  favourites('Favourites'),
  chats('Chats'),
  archived('Archived'),
  groups('Groups');

  const ChatTab(this.label);

  final String label;
}

/// Every conversation lives in exactly one tab (spec F10.1): Archived wins,
/// then Favourites, then Groups, else Chats. An archived chat where you've
/// been @mentioned since you last read it comes back to Chats or Groups.
ChatTab chatTabFor({
  required bool archived,
  required bool favourite,
  required bool isGroup,
  required bool mentioned,
}) {
  if (archived && !mentioned) return ChatTab.archived;
  if (archived) return isGroup ? ChatTab.groups : ChatTab.chats;
  if (favourite) return ChatTab.favourites;
  return isGroup ? ChatTab.groups : ChatTab.chats;
}

/// The system message when a streak first reaches a week (spec F11).
const String streakStartedText = 'You both messaged this week. Streak started.';

/// Group names: 3 to 40 characters (spec F10.5).
const int groupNameMin = 3;
const int groupNameMax = 40;

/// The server's group kinds (spec F10.4). Groups tab sections follow them.
enum GroupKind {
  intake('Class'),
  country('Country'),
  club('Clubs'),
  interest('Interest'),
  study('Study'),
  custom('Groups');

  const GroupKind(this.section);

  /// The Groups tab section heading.
  final String section;
}

enum MessageType { text, photo, postShare, system }

/// Where a message is on its way to the server. Only messages the signed-in
/// user just wrote are ever anything but [sent].
enum MessageDelivery { sending, sent, failed }

/// A post shared into a chat (spec F5), shown as a mini card.
class SharedPost extends Equatable {
  const SharedPost({
    required this.id,
    this.author,
    this.text = '',
    this.photoUrl,
    this.unavailable = false,
  });

  final String id;
  final UserSummary? author;
  final String text;
  final String? photoUrl;

  /// Removed, or by someone blocked.
  final bool unavailable;

  @override
  List<Object?> get props => [id, author, text, photoUrl, unavailable];
}

/// One message in a conversation.
class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.sender,
    required this.text,
    required this.sentAt,
    required this.isMine,
    this.clientId,
    this.type = MessageType.text,
    this.photoUrl,
    this.photoAlt,
    this.post,
    this.deleted = false,
    this.delivery = MessageDelivery.sent,
  });

  final String id;
  final String conversationId;

  /// Null for system messages ("Streak started.").
  final UserSummary? sender;
  final String text;
  final DateTime sentAt;

  /// Written by the signed-in user.
  final bool isMine;

  /// Chosen by this phone, so a retry is never a duplicate (spec F10 AC).
  final String? clientId;
  final MessageType type;
  final String? photoUrl;

  /// The sender's description of the photo (WCAG 1.1.1), or null.
  final String? photoAlt;
  final SharedPost? post;
  final bool deleted;
  final MessageDelivery delivery;

  bool get isSystem => type == MessageType.system;

  ChatMessage copyWith({MessageDelivery? delivery}) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      sender: sender,
      text: text,
      sentAt: sentAt,
      isMine: isMine,
      clientId: clientId,
      type: type,
      photoUrl: photoUrl,
      photoAlt: photoAlt,
      post: post,
      deleted: deleted,
      delivery: delivery ?? this.delivery,
    );
  }

  @override
  List<Object?> get props => [
    id,
    conversationId,
    sender,
    text,
    sentAt,
    isMine,
    clientId,
    type,
    photoUrl,
    photoAlt,
    post,
    deleted,
    delivery,
  ];
}

/// A weekly streak with the other person (spec F11).
class ChatStreak extends Equatable {
  const ChatStreak({required this.weeks, this.paused = false});

  final int weeks;
  final bool paused;

  @override
  List<Object?> get props => [weeks, paused];
}

/// A conversation as the signed-in user sees it in their chat list.
class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.kind,
    required this.title,
    required this.updatedAt,
    this.otherUser,
    this.groupId,
    this.groupKind,
    this.groupColour,
    this.groupAvatarUrl,
    this.memberCount = 2,
    this.preview,
    this.unread = false,
    this.mentioned = false,
    this.favourite = false,
    this.archived = false,
    this.muted = false,
    this.requestSent = false,
    this.streak,
  });

  final String id;
  final ConversationKind kind;

  /// The other student's name, or the group's.
  final String title;
  final UserSummary? otherUser;
  final String? groupId;
  final GroupKind? groupKind;

  /// 1..12, from the group's name.
  final int? groupColour;
  final String? groupAvatarUrl;
  final int memberCount;

  /// "Grace: notes are in…", or null before the first message.
  final String? preview;

  /// Something from someone else since you last read it.
  final bool unread;

  /// Someone @mentioned you since you last read it.
  final bool mentioned;
  final bool favourite;
  final bool archived;
  final bool muted;

  /// Your first message is waiting for them to accept (spec F10.2).
  final bool requestSent;
  final ChatStreak? streak;

  /// When the latest message was sent, or when the conversation started.
  final DateTime updatedAt;

  bool get isGroup => kind == ConversationKind.group;

  ChatTab get tab => chatTabFor(
    archived: archived,
    favourite: favourite,
    isGroup: isGroup,
    mentioned: mentioned,
  );

  Conversation copyWith({
    bool? favourite,
    bool? archived,
    bool? muted,
    bool? unread,
    bool? mentioned,
    String? preview,
    DateTime? updatedAt,
    bool? requestSent,
  }) {
    return Conversation(
      id: id,
      kind: kind,
      title: title,
      updatedAt: updatedAt ?? this.updatedAt,
      otherUser: otherUser,
      groupId: groupId,
      groupKind: groupKind,
      groupColour: groupColour,
      groupAvatarUrl: groupAvatarUrl,
      memberCount: memberCount,
      preview: preview ?? this.preview,
      unread: unread ?? this.unread,
      mentioned: mentioned ?? this.mentioned,
      favourite: favourite ?? this.favourite,
      archived: archived ?? this.archived,
      muted: muted ?? this.muted,
      requestSent: requestSent ?? this.requestSent,
      streak: streak,
    );
  }

  @override
  List<Object?> get props => [
    id,
    kind,
    title,
    updatedAt,
    otherUser,
    groupId,
    groupKind,
    groupColour,
    groupAvatarUrl,
    memberCount,
    preview,
    unread,
    mentioned,
    favourite,
    archived,
    muted,
    requestSent,
    streak,
  ];
}

/// A first message from someone you don't follow (spec F10.2).
class MessageRequest extends Equatable {
  const MessageRequest({
    required this.id,
    required this.conversationId,
    required this.sender,
    required this.message,
    required this.sentAt,
    this.programme = '',
    this.sharedContext = const [],
    this.fromIntro = false,
  });

  final String id;
  final String conversationId;
  final UserSummary sender;
  final String programme;

  /// "You were both at Debate night", strongest first.
  final List<String> sharedContext;
  final String message;
  final DateTime sentAt;

  /// Came from "Say hi" on an intro: the context shows prominently.
  final bool fromIntro;

  @override
  List<Object?> get props => [
    id,
    conversationId,
    sender,
    programme,
    sharedContext,
    message,
    sentAt,
    fromIntro,
  ];
}

/// A page of messages plus what's happening right now.
class MessagePage extends Equatable {
  const MessagePage({
    required this.messages,
    this.olderCursor,
    this.typing = const [],
    this.pendingRequestFromMe,
    this.pendingRequestId,
  });

  /// Oldest first.
  final List<ChatMessage> messages;

  /// Pass back as `before` for older messages; null at the start.
  final String? olderCursor;

  /// Ids of others typing now.
  final List<String> typing;

  /// A request is pending: true if you sent it, false if it's to you.
  final bool? pendingRequestFromMe;
  final String? pendingRequestId;

  @override
  List<Object?> get props => [
    messages,
    olderCursor,
    typing,
    pendingRequestFromMe,
    pendingRequestId,
  ];
}

/// What the composer sends.
class OutgoingMessage extends Equatable {
  const OutgoingMessage({
    required this.clientId,
    this.type = MessageType.text,
    this.text = '',
    this.mediaId,
    this.mediaAlt,
    this.postId,
  });

  final String clientId;
  final MessageType type;
  final String text;
  final String? mediaId;

  /// "Describe this photo", up to 120 characters.
  final String? mediaAlt;
  final String? postId;

  @override
  List<Object?> get props => [clientId, type, text, mediaId, mediaAlt, postId];
}

/// A group just made (spec F10.5).
class CreatedGroup extends Equatable {
  const CreatedGroup({
    required this.groupId,
    required this.conversationId,
    required this.name,
    required this.open,
    required this.invited,
  });

  final String groupId;
  final String conversationId;
  final String name;
  final bool open;
  final int invited;

  @override
  List<Object?> get props => [groupId, conversationId, name, open, invited];
}
