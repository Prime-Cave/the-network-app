import 'dart:async';

import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/profile/domain/country.dart';

/// A stored conversation.
class ConversationRecord {
  ConversationRecord({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.participantIds = const {},
    this.countryCode,
    this.clubId,
    this.groupKind,
    this.name,
    this.memberIds,
    this.open = true,
  });

  final String id;
  final ConversationKind kind;
  final DateTime createdAt;

  /// The two students in a direct conversation. Empty for a group.
  final Set<String> participantIds;

  /// The country of a country group.
  final String? countryCode;

  /// The club of a club group.
  final String? clubId;
  final GroupKind? groupKind;

  /// A group someone made: its name and members.
  final String? name;
  final Set<String>? memberIds;
  final bool open;
}

/// A stored message.
class MessageRecord {
  MessageRecord({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.clientId,
    this.type = MessageType.text,
    this.photoUrl,
    this.photoAlt,
    this.postId,
  });

  final String id;
  final String conversationId;

  /// Null for a system message.
  final String? senderId;
  final String text;
  final DateTime sentAt;
  final String? clientId;
  final MessageType type;
  final String? photoUrl;
  final String? photoAlt;
  final String? postId;
  bool deleted = false;
}

enum RequestState { pending, accepted, deleted }

/// A first message to someone who doesn't follow the sender (spec F10.2).
class RequestRecord {
  RequestRecord({
    required this.id,
    required this.conversationId,
    required this.fromId,
    required this.toId,
    required this.createdAt,
    this.fromIntro = false,
  });

  final String id;
  final String conversationId;
  final String fromId;
  final String toId;
  final DateTime createdAt;
  final bool fromIntro;
  RequestState state = RequestState.pending;
}

/// One student's own settings for one conversation.
class MemberFlags {
  bool favourite = false;
  bool archived = false;
  bool muted = false;
  DateTime? mentionedAt;
}

/// The chat part of the in-memory backend. It follows the server's rules
/// (spec F10, F11) so the mock app behaves like the real one.
///
/// A country or club group's members are worked out, never stored: a
/// student is in the group for the country on their profile, and a club's
/// group holds the club's members.
class MockChatStore {
  MockChatStore(this._backend);

  final MockBackend _backend;

  final List<ConversationRecord> conversations = [];
  final List<MessageRecord> messages = [];
  final List<RequestRecord> requests = [];

  /// conversation id -> user id -> when that user last read it.
  final Map<String, Map<String, DateTime>> lastRead = {};

  /// "conversationId|userId" -> flags.
  final Map<String, MemberFlags> _flags = {};

  /// Pair key -> streak. Pair keys are the two ids, sorted, joined by "|".
  final Map<String, ChatStreak> streaks = {};

  /// "pairKey|week" for weeks already counted, so a week counts once.
  final Set<String> _countedWeeks = {};

  /// conversation id -> user id -> typing until.
  final Map<String, Map<String, DateTime>> typing = {};

  int _createdConversations = 0;
  int _createdMessages = 0;
  int _createdRequests = 0;

  final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// The id of every conversation that changed.
  Stream<String> get changes => _changes.stream;

  static String groupIdFor(String countryCode) =>
      'g_${countryCode.toLowerCase()}';

  static String clubGroupIdFor(String clubId) => 'k_$clubId';

  static String pairKey(String a, String b) =>
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  MemberFlags flagsFor(String conversationId, String userId) =>
      _flags['$conversationId|$userId'] ??= MemberFlags();

  bool isMember(ConversationRecord record, String userId) {
    final clubId = record.clubId;
    final members = record.memberIds;
    return switch (record.kind) {
      ConversationKind.direct => record.participantIds.contains(userId),
      ConversationKind.group when members != null => members.contains(userId),
      ConversationKind.group when clubId != null => _backend.clubs.isMember(
        clubId,
        userId,
      ),
      ConversationKind.group =>
        record.countryCode != null &&
            _backend.users[userId]?.countryCode == record.countryCode,
    };
  }

  ConversationRecord? findConversation(String conversationId) {
    for (final record in conversations) {
      if (record.id == conversationId) return record;
    }
    return null;
  }

  /// The conversation, if [userId] belongs to it and may see it.
  ConversationRecord requireConversation(String conversationId, String userId) {
    final record = findConversation(conversationId);
    if (record == null ||
        !isMember(record, userId) ||
        (record.kind == ConversationKind.direct &&
            _backend.isBlockedEitherWay(userId, otherIn(record, userId)))) {
      throw const NotFoundFailure('That conversation no longer exists.');
    }
    return record;
  }

  String otherIn(ConversationRecord record, String userId) => record
      .participantIds
      .firstWhere((id) => id != userId, orElse: () => userId);

  /// The group for [countryCode], created the first time anyone needs it.
  ConversationRecord countryGroup(String countryCode) {
    final code = countryCode.toUpperCase();
    final existing = findConversation(groupIdFor(code));
    if (existing != null) return existing;
    final record = ConversationRecord(
      id: groupIdFor(code),
      kind: ConversationKind.group,
      groupKind: GroupKind.country,
      countryCode: code,
      createdAt: _backend.clock(),
    );
    conversations.add(record);
    return record;
  }

  /// The group chat for the club with [clubId], created if needed.
  ConversationRecord clubGroup(String clubId) {
    final existing = findConversation(clubGroupIdFor(clubId));
    if (existing != null) return existing;
    final record = ConversationRecord(
      id: clubGroupIdFor(clubId),
      kind: ConversationKind.group,
      groupKind: GroupKind.club,
      clubId: clubId,
      createdAt: _backend.clock(),
    );
    conversations.add(record);
    return record;
  }

  /// A group a student made (spec F10.5).
  ConversationRecord createGroup({
    required String ownerId,
    required String name,
    required bool open,
    required Set<String> memberIds,
  }) {
    _createdConversations += 1;
    final record = ConversationRecord(
      id: 'c_group_$_createdConversations',
      kind: ConversationKind.group,
      // Open groups are clubs; closed ones custom (spec F10.4).
      groupKind: open ? GroupKind.club : GroupKind.custom,
      name: name,
      open: open,
      memberIds: {ownerId, ...memberIds},
      createdAt: _backend.clock(),
    );
    conversations.add(record);
    _changes.add(record.id);
    return record;
  }

  bool isGroupNameTaken(String name) {
    final key = name.trim().toLowerCase();
    return _backend.clubs.isNameTaken(name) ||
        conversations.any((c) => c.name?.toLowerCase() == key);
  }

  /// The direct conversation between two students, started if needed.
  ConversationRecord directBetween(String userId, String otherUserId) {
    for (final record in conversations) {
      if (record.kind == ConversationKind.direct &&
          record.participantIds.containsAll([userId, otherUserId])) {
        return record;
      }
    }
    _createdConversations += 1;
    final record = ConversationRecord(
      id: 'c_new_$_createdConversations',
      kind: ConversationKind.direct,
      participantIds: {userId, otherUserId},
      createdAt: _backend.clock(),
    );
    conversations.add(record);
    return record;
  }

  RequestRecord? requestIn(String conversationId) {
    for (final request in requests) {
      if (request.conversationId == conversationId) return request;
    }
    return null;
  }

  /// What [userId] sees in their chat list: their groups, and every direct
  /// conversation that has started, except requests waiting for them and
  /// ones with someone blocked either way.
  List<ConversationRecord> listFor(String userId) {
    final countryCode = _backend.users[userId]?.countryCode;
    if (countryCode != null) countryGroup(countryCode);
    return [
      for (final record in conversations)
        if (isMember(record, userId) && _visibleTo(record, userId)) record,
    ];
  }

  bool _visibleTo(ConversationRecord record, String userId) {
    if (record.kind == ConversationKind.group) return true;
    if (lastMessageIn(record.id) == null) return false;
    if (_backend.isBlockedEitherWay(userId, otherIn(record, userId))) {
      return false;
    }
    final request = requestIn(record.id);
    return request == null ||
        request.state == RequestState.accepted ||
        request.fromId == userId;
  }

  MessageRecord? lastMessageIn(String conversationId) {
    MessageRecord? latest;
    for (final message in messages) {
      if (message.conversationId == conversationId &&
          (latest == null || !message.sentAt.isBefore(latest.sentAt))) {
        latest = message;
      }
    }
    return latest;
  }

  /// Whether [a] and [b] have a direct chat with at least one message.
  bool hasMessagesBetween(String a, String b) {
    for (final record in conversations) {
      if (record.kind == ConversationKind.direct &&
          record.participantIds.containsAll([a, b]) &&
          messages.any((m) => m.conversationId == record.id)) {
        return true;
      }
    }
    return false;
  }

  List<MessageRecord> messagesIn(String conversationId) {
    return [
      for (final message in messages)
        if (message.conversationId == conversationId) message,
    ]..sort((a, b) => a.sentAt.compareTo(b.sentAt));
  }

  bool isUnread(ConversationRecord record, String userId) {
    final last = lastMessageIn(record.id);
    if (last == null || last.senderId == userId) return false;
    final readAt = lastRead[record.id]?[userId];
    return readAt == null || last.sentAt.isAfter(readAt);
  }

  bool isMentioned(ConversationRecord record, String userId) {
    final at = flagsFor(record.id, userId).mentionedAt;
    if (at == null) return false;
    final readAt = lastRead[record.id]?[userId];
    return readAt == null || at.isAfter(readAt);
  }

  int memberCount(ConversationRecord record) {
    final clubId = record.clubId;
    final members = record.memberIds;
    return switch (record.kind) {
      ConversationKind.direct => record.participantIds.length,
      ConversationKind.group when members != null => members.length,
      ConversationKind.group when clubId != null =>
        _backend.clubs.find(clubId)?.members.length ?? 0,
      ConversationKind.group =>
        _backend.users.values
            .where((user) => user.countryCode == record.countryCode)
            .length,
    };
  }

  /// Stores a message from [senderId] and applies the request, mention and
  /// streak rules. A repeated [clientId] returns the stored message.
  MessageRecord addMessage({
    required String conversationId,
    required String senderId,
    String text = '',
    String? clientId,
    MessageType type = MessageType.text,
    String? photoUrl,
    String? photoAlt,
    String? postId,
  }) {
    if (clientId != null) {
      for (final message in messages) {
        if (message.senderId == senderId && message.clientId == clientId) {
          return message;
        }
      }
    }
    final record = findConversation(conversationId)!;
    if (record.kind == ConversationKind.direct) {
      _applyRequestRules(record, senderId);
    }
    _createdMessages += 1;
    final message = MessageRecord(
      id: 'm_new_$_createdMessages',
      conversationId: conversationId,
      senderId: senderId,
      text: text,
      sentAt: _backend.clock(),
      clientId: clientId,
      type: type,
      photoUrl: photoUrl,
      photoAlt: photoAlt,
      postId: postId,
    );
    messages.add(message);
    (lastRead[conversationId] ??= {})[senderId] = message.sentAt;
    typing[conversationId]?.remove(senderId);
    if (record.kind == ConversationKind.group) {
      _applyMentions(record, senderId, text, message.sentAt);
    } else {
      _recordStreak(record, senderId);
    }
    _changes.add(conversationId);
    return message;
  }

  void _applyRequestRules(ConversationRecord record, String senderId) {
    final otherId = otherIn(record, senderId);
    final request = requestIn(record.id);
    final other = _backend.users[otherId];
    final name = other?.firstName.isNotEmpty == true
        ? other!.firstName
        : 'They';
    if (request != null) {
      if (request.state == RequestState.accepted) return;
      if (request.toId == senderId) {
        // Replying accepts.
        request.state = RequestState.accepted;
        return;
      }
      if (request.state == RequestState.deleted) {
        throw ValidationFailure(
          "$name didn't accept your message.",
          code: 'request_declined',
        );
      }
      throw ValidationFailure(
        'You can send one message until $name accepts.',
        code: 'request_pending',
      );
    }
    final chatted = messages.any(
      (m) => m.conversationId == record.id && m.type != MessageType.system,
    );
    if (chatted || _backend.isFollowing(otherId, senderId)) return;
    _createdRequests += 1;
    requests.add(
      RequestRecord(
        id: 'r_new_$_createdRequests',
        conversationId: record.id,
        fromId: senderId,
        toId: otherId,
        createdAt: _backend.clock(),
      ),
    );
  }

  void _applyMentions(
    ConversationRecord record,
    String senderId,
    String text,
    DateTime at,
  ) {
    final names = {
      for (final match in RegExp(r'@([a-z0-9._]{3,30})').allMatches(text))
        match.group(1)!,
    };
    if (names.isEmpty) return;
    for (final user in _backend.users.values) {
      if (user.id != senderId &&
          names.contains(user.username) &&
          isMember(record, user.id)) {
        final flags = flagsFor(record.id, user.id);
        flags.mentionedAt = at;
      }
    }
  }

  void _recordStreak(ConversationRecord record, String senderId) {
    final otherId = otherIn(record, senderId);
    final key = pairKey(senderId, otherId);
    final week = isoWeek(_backend.clock());
    final counted = '$key|$week';
    if (_countedWeeks.contains(counted)) return;
    final senders = {
      for (final m in messages)
        if (m.conversationId == record.id &&
            m.type != MessageType.system &&
            m.senderId != null &&
            isoWeek(m.sentAt) == week)
          m.senderId!,
    };
    if (!senders.containsAll([senderId, otherId])) return;
    _countedWeeks.add(counted);
    final current = streaks[key];
    if (current == null) {
      streaks[key] = const ChatStreak(weeks: 1);
      _createdMessages += 1;
      messages.add(
        MessageRecord(
          id: 'm_new_$_createdMessages',
          conversationId: record.id,
          senderId: null,
          text: streakStartedText,
          sentAt: _backend.clock().add(const Duration(milliseconds: 1)),
          clientId: 'streak:$key:$week',
          type: MessageType.system,
        ),
      );
    } else if (current.paused) {
      streaks[key] = ChatStreak(weeks: current.weeks + 1);
    }
  }

  /// "2026-W46".
  static String isoWeek(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final thursday = day.add(Duration(days: 4 - day.weekday));
    final firstDay = DateTime.utc(thursday.year);
    final week = thursday.difference(firstDay).inDays ~/ 7 + 1;
    return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
  }

  void markRead(String conversationId, String userId) {
    final latest = lastMessageIn(conversationId);
    final at = latest?.sentAt ?? _backend.clock();
    (lastRead[conversationId] ??= {})[userId] = at;
    flagsFor(conversationId, userId).mentionedAt = null;
    _changes.add(conversationId);
  }

  void setTyping(String conversationId, String userId) {
    (typing[conversationId] ??= {})[userId] = _backend.clock().add(
      const Duration(seconds: 6),
    );
    _changes.add(conversationId);
  }

  List<String> typingIn(String conversationId, String viewerId) {
    final now = _backend.clock();
    return [
      for (final entry in (typing[conversationId] ?? {}).entries)
        if (entry.key != viewerId && entry.value.isAfter(now)) entry.key,
    ];
  }

  void deleteMessage(MessageRecord message) {
    message.deleted = true;
    _changes.add(message.conversationId);
  }

  void notifyChanged(String conversationId) => _changes.add(conversationId);

  ChatMessage messageFor(MessageRecord record, {required String viewerId}) {
    final senderId = record.senderId;
    final postId = record.postId;
    return ChatMessage(
      id: record.id,
      conversationId: record.conversationId,
      sender: senderId == null
          ? null
          : _backend.requireUser(senderId).toSummary(),
      text: record.deleted ? '' : record.text,
      sentAt: record.sentAt,
      isMine: senderId == viewerId,
      clientId: record.clientId,
      type: record.type,
      photoUrl: record.deleted ? null : record.photoUrl,
      photoAlt: record.deleted ? null : record.photoAlt,
      post: record.deleted || postId == null ? null : _sharedPost(postId),
      deleted: record.deleted,
    );
  }

  SharedPost _sharedPost(String postId) {
    for (final post in _backend.posts) {
      if (post.id == postId) {
        return SharedPost(
          id: post.id,
          author: _backend.requireUser(post.authorId).toSummary(),
          text: post.text.length > 280
              ? post.text.substring(0, 280)
              : post.text,
        );
      }
    }
    return SharedPost(id: postId, unavailable: true);
  }

  String? _preview(ConversationRecord record, String viewerId) {
    final last = lastMessageIn(record.id);
    if (last == null) return null;
    final mine = last.senderId == viewerId;
    final body = last.deleted
        ? 'Message deleted'
        : switch (last.type) {
            MessageType.photo => 'Photo',
            MessageType.postShare => 'Shared a post',
            _ => last.text,
          };
    if (last.type == MessageType.system) return body;
    if (mine) return 'You: $body';
    if (record.kind == ConversationKind.group && last.senderId != null) {
      return '${_backend.requireUser(last.senderId!).firstName}: $body';
    }
    return body;
  }

  ChatStreak? streakWith(String viewerId, String otherId) {
    if (!_backend.settings.streaksOn) return null;
    return streaks[pairKey(viewerId, otherId)];
  }

  /// The conversation in [record] as [viewerId] sees it.
  Conversation conversationFor(
    ConversationRecord record, {
    required String viewerId,
  }) {
    final last = lastMessageIn(record.id);
    final updatedAt = last?.sentAt ?? record.createdAt;
    final flags = flagsFor(record.id, viewerId);
    final request = requestIn(record.id);

    if (record.kind == ConversationKind.direct) {
      final otherId = otherIn(record, viewerId);
      final other = _backend.requireUser(otherId).toSummary();
      return Conversation(
        id: record.id,
        kind: record.kind,
        title: other.displayName,
        otherUser: other,
        preview: _preview(record, viewerId),
        unread: isUnread(record, viewerId),
        favourite: flags.favourite,
        archived: flags.archived,
        muted: flags.muted,
        requestSent:
            request != null &&
            request.state == RequestState.pending &&
            request.fromId == viewerId,
        streak: streakWith(viewerId, otherId),
        updatedAt: updatedAt,
      );
    }
    final clubId = record.clubId;
    final code = record.countryCode;
    final title =
        record.name ??
        (clubId != null
            ? _backend.clubs.find(clubId)?.name ?? 'Club'
            : Countries.byCode(code)?.name ?? 'Country group');
    return Conversation(
      id: record.id,
      kind: record.kind,
      title: title,
      groupId: clubId ?? code ?? record.id,
      groupKind: record.groupKind,
      groupColour: _colourFor(title),
      memberCount: memberCount(record),
      preview: _preview(record, viewerId),
      unread: isUnread(record, viewerId),
      mentioned: isMentioned(record, viewerId),
      favourite: flags.favourite,
      archived: flags.archived,
      muted: flags.muted,
      updatedAt: updatedAt,
    );
  }

  static int _colourFor(String name) {
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash % 12 + 1;
  }

  Future<void> dispose() async {
    await _changes.close();
  }

  // ---------------------------------------------------------------------------
  // Seed data
  // ---------------------------------------------------------------------------

  void seed() {
    final now = _backend.clock();
    const me = MockBackend.demoUserId;

    void say(
      String conversationId,
      String? senderId,
      String text,
      Duration ago, {
      MessageType type = MessageType.text,
    }) {
      messages.add(
        MessageRecord(
          id: 'm_${messages.length + 1}',
          conversationId: conversationId,
          senderId: senderId,
          text: text,
          sentAt: now.subtract(ago),
          type: type,
        ),
      );
    }

    final withMaria = ConversationRecord(
      id: 'c_maria',
      kind: ConversationKind.direct,
      participantIds: {me, 'u_maria'},
      createdAt: now.subtract(const Duration(days: 3)),
    );
    final withKenny = ConversationRecord(
      id: 'c_kenny',
      kind: ConversationKind.direct,
      participantIds: {me, 'u_kenny'},
      createdAt: now.subtract(const Duration(days: 6)),
    );
    final fromAmara = ConversationRecord(
      id: 'c_amara',
      kind: ConversationKind.direct,
      participantIds: {me, 'u_amara'},
      createdAt: now.subtract(const Duration(hours: 4)),
    );
    conversations.addAll([withMaria, withKenny, fromAmara]);
    final nigeria = countryGroup('NG');
    final kenya = countryGroup('KE');
    final codingClub = clubGroup('cl_coding');
    final photoClub = clubGroup('cl_photo');

    say(
      withKenny.id,
      'u_kenny',
      'Did you finish the BuildLog demo?',
      const Duration(days: 1, hours: 3),
    );
    say(
      withKenny.id,
      me,
      'Almost! Sharing it with the cohort tonight.',
      const Duration(days: 1, hours: 2),
    );
    say(
      withMaria.id,
      'u_maria',
      'Hey Hita! Are you coming to the Girls Who Lead workshop on Saturday?',
      const Duration(hours: 2),
    );
    say(
      withMaria.id,
      me,
      "Yes! I'll bring two friends from my cohort.",
      const Duration(hours: 1, minutes: 50),
    );
    say(
      withMaria.id,
      'u_maria',
      'Amazing, see you there 🙌',
      const Duration(minutes: 25),
    );
    say(
      fromAmara.id,
      'u_amara',
      'Hi Hita! Saw your poster for the photo walk. Can I join?',
      const Duration(hours: 4),
    );
    requests.add(
      RequestRecord(
        id: 'r_amara',
        conversationId: fromAmara.id,
        fromId: 'u_amara',
        toId: me,
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
    );
    say(
      nigeria.id,
      'u_shola',
      'Welcome to the Nigeria group! Introduce yourself 🇳🇬',
      const Duration(days: 3),
    );
    say(
      nigeria.id,
      me,
      'Hi everyone, Hita here. BSE, January 2026 intake.',
      const Duration(days: 2, hours: 20),
    );
    say(
      nigeria.id,
      'u_shola',
      "Jollof night at the hub on Friday. Who's in?",
      const Duration(hours: 5),
    );
    say(
      kenya.id,
      'u_kenny',
      'Habari! Kenyan students, say hi 👋',
      const Duration(days: 2),
    );
    say(
      codingClub.id,
      'u_kenny',
      'Build night moves to the lab this week 💻',
      const Duration(days: 1, hours: 6),
    );
    say(
      codingClub.id,
      'u_shola',
      "I'll bring the extension cables.",
      const Duration(hours: 7),
    );
    say(
      photoClub.id,
      me,
      'Saturday photo walk details are in the announcements 📷',
      const Duration(hours: 20),
    );

    streaks[pairKey(me, 'u_kenny')] = const ChatStreak(weeks: 3);
    streaks[pairKey(me, 'u_maria')] = const ChatStreak(weeks: 1, paused: true);
    flagsFor(withKenny.id, me).favourite = true;

    // Read up to (but not including) the newest message from someone else.
    lastRead[withKenny.id] = {
      me: now.subtract(const Duration(days: 1, hours: 2)),
    };
    lastRead[withMaria.id] = {
      me: now.subtract(const Duration(hours: 1, minutes: 50)),
    };
    lastRead[codingClub.id] = {
      me: now.subtract(const Duration(days: 1, hours: 6)),
    };
    lastRead[nigeria.id] = {
      me: now.subtract(const Duration(days: 2, hours: 20)),
    };
  }
}
