import 'dart:async';

import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_chat_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';

/// In-memory [ChatRepository], following the server's rules.
class MockChatRepository implements ChatRepository {
  MockChatRepository(this._backend);

  final MockBackend _backend;

  MockChatStore get _store => _backend.chat;

  @override
  Stream<void> get updates {
    return Stream<void>.multi((controller) {
      final subscriptions = [
        _store.changes.listen((_) => controller.add(null)),
        groupMembershipChanges.listen((_) => controller.add(null)),
      ];
      controller.onCancel = () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      };
    }, isBroadcast: true);
  }

  /// When the signed-in student's groups change: they changed country, or
  /// joined or left a club.
  Stream<void> get groupMembershipChanges {
    String? countryOf(String? userId) =>
        userId == null ? null : _backend.users[userId]?.countryCode;

    return Stream<void>.multi((controller) {
      var known = countryOf(_backend.currentUserId);
      final subscriptions = [
        _backend.profileUpdates.listen((profile) {
          if (profile.id != _backend.currentUserId ||
              profile.countryCode == known) {
            return;
          }
          known = profile.countryCode;
          controller.add(null);
        }),
        _backend.clubs.membershipChanges.listen((userId) {
          if (userId == _backend.currentUserId) controller.add(null);
        }),
      ];
      controller.onCancel = () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      };
    }, isBroadcast: true);
  }

  @override
  Future<List<Conversation>> getConversations() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return [
      for (final record in _store.listFor(me.id))
        _store.conversationFor(record, viewerId: me.id),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<Conversation> getConversation(String conversationId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.requireConversation(conversationId, me.id);
    return _store.conversationFor(record, viewerId: me.id);
  }

  @override
  Future<Conversation> openDirectConversation(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    if (userId == me.id) {
      throw const ValidationFailure("You can't message yourself.");
    }
    _backend.requireUser(userId);
    if (_backend.isBlockedEitherWay(me.id, userId)) {
      throw const NotFoundFailure('That account is not available.');
    }
    final record = _store.directBetween(me.id, userId);
    return _store.conversationFor(record, viewerId: me.id);
  }

  @override
  Future<Conversation> updateConversation(
    String conversationId, {
    bool? favourite,
    bool? archived,
    bool? muted,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.requireConversation(conversationId, me.id);
    final flags = _store.flagsFor(conversationId, me.id);
    if (favourite != null) flags.favourite = favourite;
    if (archived != null) {
      flags.archived = archived;
      // Archiving a chat clears any mention so it stays put.
      if (archived) flags.mentionedAt = null;
    }
    if (muted != null) flags.muted = muted;
    _store.notifyChanged(conversationId);
    return _store.conversationFor(record, viewerId: me.id);
  }

  @override
  Future<MessagePage> getMessages(
    String conversationId, {
    String? afterId,
    String? beforeCursor,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.requireConversation(conversationId, me.id);
    final all = _store.messagesIn(conversationId);
    List<MessageRecord> page;
    String? older;
    if (afterId != null) {
      final index = all.indexWhere((m) => m.id == afterId);
      page = index < 0 ? all : all.sublist(index + 1);
    } else {
      var end = all.length;
      if (beforeCursor != null) {
        final index = all.indexWhere((m) => m.id == beforeCursor);
        if (index >= 0) end = index;
      }
      final start = end > AppConfig.chatPageSize
          ? end - AppConfig.chatPageSize
          : 0;
      page = all.sublist(start, end);
      older = start > 0 ? all[start].id : null;
    }
    final request = _store.requestIn(conversationId);
    final pending = request != null && request.state == RequestState.pending;
    return MessagePage(
      messages: [
        for (final message in page) _store.messageFor(message, viewerId: me.id),
      ],
      olderCursor: older,
      typing: _store.typingIn(conversationId, me.id),
      pendingRequestFromMe: pending ? request.fromId == me.id : null,
      pendingRequestId: pending ? request.id : null,
    );
  }

  @override
  Future<ChatMessage> sendMessage(
    String conversationId,
    OutgoingMessage message,
  ) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.requireConversation(conversationId, me.id);
    final text = message.text.trim();
    switch (message.type) {
      case MessageType.text:
        if (text.isEmpty) {
          throw const ValidationFailure('Write a message first.');
        }
      case MessageType.photo:
        if (message.mediaId == null) {
          throw const ValidationFailure('Choose a photo first.');
        }
      case MessageType.postShare:
        if (message.postId == null) {
          throw const ValidationFailure('Choose a post to share.');
        }
      case MessageType.system:
        throw const ValidationFailure("That message can't be sent.");
    }
    if (text.length > AppConfig.chatMessageMaxLength) {
      throw const ValidationFailure(
        'Messages can be up to ${AppConfig.chatMessageMaxLength} characters.',
      );
    }
    final stored = _store.addMessage(
      conversationId: conversationId,
      senderId: me.id,
      text: text,
      clientId: message.clientId,
      type: message.type,
      // The mock keeps no photo bytes; the bubble shows a placeholder.
      photoUrl: null,
      photoAlt: message.type == MessageType.photo
          ? cleanPhotoAlt(message.mediaAlt)
          : null,
      postId: message.postId,
    );
    return _store.messageFor(stored, viewerId: me.id);
  }

  @override
  Future<void> markRead(String conversationId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.requireConversation(conversationId, me.id);
    _store.markRead(conversationId, me.id);
  }

  @override
  Future<void> sendTyping(String conversationId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.requireConversation(conversationId, me.id);
    _store.setTyping(conversationId, me.id);
  }

  @override
  Future<void> deleteMessage(String conversationId, String messageId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.requireConversation(conversationId, me.id);
    for (final message in _store.messages) {
      if (message.id == messageId && message.conversationId == conversationId) {
        if (message.senderId != me.id) {
          throw const ValidationFailure(
            'You can only delete your own messages.',
          );
        }
        _store.deleteMessage(message);
        return;
      }
    }
    throw const NotFoundFailure('That message no longer exists.');
  }

  @override
  Future<List<MessageRequest>> getRequests() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final result = <MessageRequest>[];
    for (final request in _store.requests) {
      if (request.toId != me.id ||
          request.state != RequestState.pending ||
          _backend.isBlockedEitherWay(me.id, request.fromId)) {
        continue;
      }
      final first = _store
          .messagesIn(request.conversationId)
          .where((m) => m.senderId == request.fromId)
          .firstOrNull;
      final sender = _backend.requireUser(request.fromId);
      result.add(
        MessageRequest(
          id: request.id,
          conversationId: request.conversationId,
          sender: sender.toSummary(),
          programme: sender.programme,
          sharedContext: [
            for (final reason in _backend.people.reasonsBetween(me, sender))
              reason.label,
          ],
          message: first == null || first.deleted ? '' : first.text,
          sentAt: request.createdAt,
          fromIntro: request.fromIntro,
        ),
      );
    }
    result.sort((a, b) => b.sentAt.compareTo(a.sentAt));
    return result;
  }

  RequestRecord _ownPending(String requestId, String me) {
    for (final request in _store.requests) {
      if (request.id == requestId &&
          request.toId == me &&
          request.state == RequestState.pending) {
        return request;
      }
    }
    throw const NotFoundFailure('That request is no longer here.');
  }

  @override
  Future<String> acceptRequest(String requestId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final request = _ownPending(requestId, me.id)
      ..state = RequestState.accepted;
    _store.notifyChanged(request.conversationId);
    return request.conversationId;
  }

  @override
  Future<void> deleteRequest(String requestId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final request = _ownPending(requestId, me.id)..state = RequestState.deleted;
    _store.notifyChanged(request.conversationId);
  }

  @override
  Future<CreatedGroup> createGroup({
    required String name,
    required bool open,
    required List<String> memberIds,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final trimmed = name.trim();
    if (trimmed.length < groupNameMin || trimmed.length > groupNameMax) {
      throw const ValidationFailure('Use 3 to 40 characters.');
    }
    if (open && _store.isGroupNameTaken(trimmed)) {
      throw const ValidationFailure(
        'A group with that name already exists.',
        code: 'name_taken',
      );
    }
    final invitees = {
      for (final id in memberIds)
        if (id != me.id &&
            _backend.users.containsKey(id) &&
            !_backend.isBlockedEitherWay(me.id, id))
          id,
    };
    final record = _store.createGroup(
      ownerId: me.id,
      name: trimmed,
      open: open,
      memberIds: invitees,
    );
    return CreatedGroup(
      groupId: record.id,
      conversationId: record.id,
      name: trimmed,
      open: open,
      invited: invitees.length,
    );
  }
}
