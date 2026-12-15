import 'package:the_network_app/features/chat/domain/chat.dart';

/// Conversations, messages, requests and groups (spec F10, F11).
///
/// Every method throws a `Failure` subtype on error.
abstract interface class ChatRepository {
  /// A hint that something changed and lists should reload now. The live
  /// app has no socket client yet, so this never fires there and the cubits
  /// poll every 10 s instead (the spec's fallback).
  Stream<void> get updates;

  /// Every conversation you can see, in all four tabs, newest first.
  Future<List<Conversation>> getConversations();

  Future<Conversation> getConversation(String conversationId);

  /// The direct conversation with [userId], started if there is none yet.
  Future<Conversation> openDirectConversation(String userId);

  /// Favourite, archive or mute.
  Future<Conversation> updateConversation(
    String conversationId, {
    bool? favourite,
    bool? archived,
    bool? muted,
  });

  /// The latest page, or messages after [afterId] (polling), or before
  /// [beforeCursor] (older).
  Future<MessagePage> getMessages(
    String conversationId, {
    String? afterId,
    String? beforeCursor,
  });

  /// Sending the same [OutgoingMessage.clientId] twice stores it once.
  Future<ChatMessage> sendMessage(
    String conversationId,
    OutgoingMessage message,
  );

  Future<void> markRead(String conversationId);

  /// "Typing…" for a few seconds.
  Future<void> sendTyping(String conversationId);

  Future<void> deleteMessage(String conversationId, String messageId);

  /// Message requests waiting for you.
  Future<List<MessageRequest>> getRequests();

  /// Returns the conversation id.
  Future<String> acceptRequest(String requestId);

  Future<void> deleteRequest(String requestId);

  /// Throws `ValidationFailure` with code `name_taken` for a taken name.
  Future<CreatedGroup> createGroup({
    required String name,
    required bool open,
    required List<String> memberIds,
  });
}
