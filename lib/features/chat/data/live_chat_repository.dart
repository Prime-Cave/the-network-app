import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';

/// [ChatRepository] against the API (spec F10, F11).
class LiveChatRepository implements ChatRepository {
  LiveChatRepository(this._api, {required String Function() currentUserId})
    : _me = currentUserId;

  final AuthorizedApi _api;
  final String Function() _me;

  /// Most pages of one tab fetched for the list.
  static const int _maxPagesPerTab = 5;

  // No socket client package yet (see docs/decisions.md): the cubits poll.
  @override
  Stream<void> get updates => const Stream.empty();

  String _id(String id) => Uri.encodeComponent(id);

  @override
  Future<List<Conversation>> getConversations() async {
    final pages = await Future.wait([
      for (final tab in ChatTab.values) _tab(tab.name),
    ]);
    final byId = <String, Conversation>{
      for (final page in pages)
        for (final conversation in page) conversation.id: conversation,
    };
    return byId.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<List<Conversation>> _tab(String tab) async {
    final result = <Conversation>[];
    String? cursor;
    for (var i = 0; i < _maxPagesPerTab; i++) {
      final body = _map(
        await _api.get(
          '/conversations',
          query: {'tab': tab, if (cursor != null) 'cursor': cursor},
        ),
      );
      for (final row in _list(body['items'])) {
        if (row is Map<String, Object?>) result.add(conversationFromJson(row));
      }
      cursor = body['nextCursor'] as String?;
      if (cursor == null) break;
    }
    return result;
  }

  @override
  Future<Conversation> getConversation(String conversationId) async {
    return conversationFromJson(
      _map(await _api.get('/conversations/${_id(conversationId)}')),
    );
  }

  @override
  Future<Conversation> openDirectConversation(String userId) async {
    final body = _map(await _api.post('/conversations/dm', {'userId': userId}));
    return getConversation(body['conversationId']! as String);
  }

  @override
  Future<Conversation> updateConversation(
    String conversationId, {
    bool? favourite,
    bool? archived,
    bool? muted,
  }) async {
    await _api.patch('/conversations/${_id(conversationId)}', {
      if (favourite != null) 'favourite': favourite,
      if (archived != null) 'archived': archived,
      if (muted != null) 'muted': muted,
    });
    return getConversation(conversationId);
  }

  @override
  Future<MessagePage> getMessages(
    String conversationId, {
    String? afterId,
    String? beforeCursor,
  }) async {
    final body = _map(
      await _api.get(
        '/conversations/${_id(conversationId)}/messages',
        query: {
          if (afterId != null) 'after': afterId,
          if (beforeCursor != null) 'cursor': beforeCursor,
        },
      ),
    );
    final me = _me();
    final request = body['request'];
    return MessagePage(
      messages: [
        for (final row in _list(body['items']))
          if (row is Map<String, Object?>) messageFromJson(row, viewerId: me),
      ],
      olderCursor: body['nextCursor'] as String?,
      typing: [
        for (final id in _list(body['typing']))
          if (id is String) id,
      ],
      pendingRequestFromMe: request is Map ? request['fromMe'] == true : null,
      pendingRequestId: request is Map ? request['id'] as String? : null,
    );
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    OutgoingMessage message,
  ) async {
    final body = _map(
      await _api.post('/conversations/${_id(conversationId)}/messages', {
        'clientId': message.clientId,
        'type': _typeName(message.type),
        if (message.text.trim().isNotEmpty) 'text': message.text.trim(),
        if (message.mediaId != null) 'mediaId': message.mediaId,
        if (message.mediaId != null &&
            (message.mediaAlt?.trim() ?? '').isNotEmpty)
          'mediaAlt': message.mediaAlt!.trim(),
        if (message.postId != null) 'postId': message.postId,
      }),
    );
    return messageFromJson(body, viewerId: _me());
  }

  @override
  Future<void> markRead(String conversationId) async {
    await _api.post('/conversations/${_id(conversationId)}/read');
  }

  @override
  Future<void> sendTyping(String conversationId) async {
    await _api.post('/conversations/${_id(conversationId)}/typing');
  }

  @override
  Future<void> deleteMessage(String conversationId, String messageId) async {
    await _api.delete(
      '/conversations/${_id(conversationId)}/messages/${_id(messageId)}',
    );
  }

  @override
  Future<List<MessageRequest>> getRequests() async {
    final body = _map(await _api.get('/requests'));
    return [
      for (final row in _list(body['items']))
        if (row is Map<String, Object?>) requestFromJson(row),
    ];
  }

  @override
  Future<String> acceptRequest(String requestId) async {
    final body = _map(await _api.post('/requests/${_id(requestId)}/accept'));
    return body['conversationId']! as String;
  }

  @override
  Future<void> deleteRequest(String requestId) async {
    await _api.post('/requests/${_id(requestId)}/delete');
  }

  @override
  Future<CreatedGroup> createGroup({
    required String name,
    required bool open,
    required List<String> memberIds,
  }) async {
    final body = _map(
      await _api.post('/groups', {
        'name': name.trim(),
        'open': open,
        'memberIds': memberIds,
      }),
    );
    return CreatedGroup(
      groupId: body['id']! as String,
      conversationId: body['conversationId']! as String,
      name: body['name'] as String? ?? name.trim(),
      open: body['open'] as bool? ?? open,
      invited: (body['invited'] as num?)?.toInt() ?? 0,
    );
  }
}

String _typeName(MessageType type) => switch (type) {
  MessageType.postShare => 'post_share',
  _ => type.name,
};

MessageType _type(Object? name) => switch (name) {
  'photo' => MessageType.photo,
  'post_share' => MessageType.postShare,
  'system' => MessageType.system,
  _ => MessageType.text,
};

/// A row of `GET /conversations` or `GET /conversations/:id`.
Conversation conversationFromJson(Map<String, Object?> json) {
  final isGroup = json['type'] == 'group';
  final group = json['group'];
  final user = json['user'];
  final last = json['lastMessage'];
  final streak = json['streak'];
  final updatedAt =
      DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
      (last is Map
          ? DateTime.tryParse(last['createdAt'] as String? ?? '')
          : null) ??
      DateTime.fromMillisecondsSinceEpoch(0);
  return Conversation(
    id: json['id']! as String,
    kind: isGroup ? ConversationKind.group : ConversationKind.direct,
    title: json['title'] as String? ?? '',
    otherUser: user is Map<String, Object?> ? userSummaryFromJson(user) : null,
    groupId: group is Map ? group['id'] as String? : null,
    groupKind: group is Map
        ? GroupKind.values.asNameMap()[group['kind']] ?? GroupKind.custom
        : null,
    groupColour: group is Map ? (group['colour'] as num?)?.toInt() : null,
    groupAvatarUrl: group is Map ? group['avatar'] as String? : null,
    memberCount: group is Map
        ? (group['memberCount'] as num?)?.toInt() ?? 0
        : 2,
    preview: last is Map ? last['preview'] as String? : null,
    unread: json['unread'] == true,
    mentioned: json['mentioned'] == true,
    favourite: json['favourite'] == true,
    archived: json['archived'] == true,
    muted: json['muted'] == true,
    requestSent: json['requestSent'] == true,
    streak: streak is Map
        ? ChatStreak(
            weeks: (streak['weeks'] as num?)?.toInt() ?? 0,
            paused: streak['status'] == 'paused',
          )
        : null,
    updatedAt: updatedAt.toLocal(),
  );
}

/// One message from the API.
ChatMessage messageFromJson(
  Map<String, Object?> json, {
  required String viewerId,
}) {
  final sender = json['sender'];
  final photo = json['photo'];
  final post = json['post'];
  return ChatMessage(
    id: json['id']! as String,
    conversationId: json['conversationId'] as String? ?? '',
    sender: sender is Map<String, Object?> ? userSummaryFromJson(sender) : null,
    text: json['text'] as String? ?? '',
    sentAt:
        (DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0))
            .toLocal(),
    isMine: json['mine'] == true || (sender is Map && sender['id'] == viewerId),
    clientId: json['clientId'] as String?,
    type: _type(json['type']),
    photoUrl: photo is Map ? photo['url'] as String? : null,
    photoAlt: photo is Map ? photo['alt'] as String? : null,
    post: post is Map<String, Object?> ? _sharedPost(post) : null,
    deleted: json['deleted'] == true,
  );
}

SharedPost _sharedPost(Map<String, Object?> json) {
  final author = json['author'];
  return SharedPost(
    id: json['id']! as String,
    author: author is Map<String, Object?> ? userSummaryFromJson(author) : null,
    text: json['text'] as String? ?? '',
    photoUrl: json['photo'] as String?,
    unavailable: json['unavailable'] == true,
  );
}

/// One row of `GET /requests`.
MessageRequest requestFromJson(Map<String, Object?> json) {
  final user = _map(json['user']);
  final shared = _map(json['sharedContext']);
  final message = _map(json['message']);
  final programme = user['programme'] as String?;
  return MessageRequest(
    id: json['id']! as String,
    conversationId: json['conversationId']! as String,
    sender: userSummaryFromJson(user),
    programme: programme == null ? '' : programmeLabel(programme),
    sharedContext: [
      for (final c in _list(shared['contexts']))
        if (c is Map && c['label'] is String) c['label']! as String,
    ],
    message: message['text'] as String? ?? '',
    sentAt:
        (DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0))
            .toLocal(),
    fromIntro: json['fromIntro'] == true,
  );
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
