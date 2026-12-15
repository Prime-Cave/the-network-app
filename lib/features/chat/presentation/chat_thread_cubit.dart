import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:uuid/uuid.dart';

enum ChatThreadStatus { loading, loaded, failure }

class ChatThreadState extends Equatable {
  const ChatThreadState({
    this.status = ChatThreadStatus.loading,
    this.conversation,
    this.messages = const [],
    this.olderCursor,
    this.loadingOlder = false,
    this.typing = const [],
    this.pendingRequestFromMe,
    this.pendingRequestId,
    this.failure,
    this.sendFailure,
    this.requestHandled = false,
    this.firstContext,
    this.left = false,
    this.quote,
    this.openers = const [],
  });

  final ChatThreadStatus status;
  final Conversation? conversation;

  /// Oldest first, including messages still sending or that failed.
  final List<ChatMessage> messages;

  /// Set while there are older messages to load.
  final String? olderCursor;
  final bool loadingOlder;

  /// Ids of others typing now.
  final List<String> typing;

  /// A request is pending: true if you sent it, false if it's to you.
  final bool? pendingRequestFromMe;
  final String? pendingRequestId;

  /// Why the conversation could not be opened or, while it is showing,
  /// refreshed.
  final Failure? failure;

  /// Why the latest send failed. Shown once; the message stays in the list
  /// marked as not sent.
  final Failure? sendFailure;

  /// The request was deleted from here: the screen closes.
  final bool requestHandled;

  /// A new DM before any message: why you might know each other, and
  /// whether your first message will arrive as a request (spec F10.3).
  final FirstContext? firstContext;

  /// You blocked them from here: the screen closes.
  final bool left;

  /// The post you're replying to (spec F3: "Reply opens a private chat with
  /// the post quoted"). The next message carries it.
  final SharedPost? quote;

  /// Compass openers for a first conversation (spec F10.3): tapping one
  /// fills the composer; nothing is sent.
  final List<String> openers;

  /// A request to you: reading is fine, the composer waits for Accept.
  bool get awaitingMyAnswer => pendingRequestFromMe == false;

  /// The one message you may send before they accept is sent.
  bool get waitingForThem =>
      pendingRequestFromMe == true || (conversation?.requestSent ?? false);

  ChatThreadState copyWith({
    ChatThreadStatus? status,
    Conversation? conversation,
    List<ChatMessage>? messages,
    String? Function()? olderCursor,
    bool? loadingOlder,
    List<String>? typing,
    bool? Function()? pendingRequestFromMe,
    String? Function()? pendingRequestId,
    Failure? Function()? failure,
    Failure? Function()? sendFailure,
    bool? requestHandled,
    FirstContext? Function()? firstContext,
    bool? left,
    SharedPost? Function()? quote,
    List<String>? openers,
  }) {
    return ChatThreadState(
      status: status ?? this.status,
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      olderCursor: olderCursor != null ? olderCursor() : this.olderCursor,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      typing: typing ?? this.typing,
      pendingRequestFromMe: pendingRequestFromMe != null
          ? pendingRequestFromMe()
          : this.pendingRequestFromMe,
      pendingRequestId: pendingRequestId != null
          ? pendingRequestId()
          : this.pendingRequestId,
      failure: failure != null ? failure() : this.failure,
      sendFailure: sendFailure != null ? sendFailure() : this.sendFailure,
      requestHandled: requestHandled ?? this.requestHandled,
      firstContext: firstContext != null ? firstContext() : this.firstContext,
      left: left ?? this.left,
      quote: quote != null ? quote() : this.quote,
      openers: openers ?? this.openers,
    );
  }

  @override
  List<Object?> get props => [
    status,
    conversation,
    messages,
    olderCursor,
    loadingOlder,
    typing,
    pendingRequestFromMe,
    pendingRequestId,
    failure,
    sendFailure,
    requestHandled,
    firstContext,
    left,
    quote,
    openers,
  ];
}

/// The card at the top of a brand-new DM.
class FirstContext extends Equatable {
  const FirstContext({
    required this.firstName,
    required this.reasons,
    required this.arrivesAsRequest,
  });

  final String firstName;
  final List<String> reasons;
  final bool arrivesAsRequest;

  @override
  List<Object?> get props => [firstName, reasons, arrivesAsRequest];
}

/// One conversation: messages, sending (with a retry-safe client id),
/// photos, typing, requests and polling for news.
///
/// Opened either by [conversationId] or, for "Message" on a profile, by
/// [withUserId], which starts the direct conversation if there is none.
class ChatThreadCubit extends Cubit<ChatThreadState> {
  ChatThreadCubit({
    required ChatRepository repository,
    required UserSummary me,
    this.conversationId,
    this.withUserId,
    MediaRepository? media,
    ProfileRepository? profiles,
    DateTime Function()? clock,
    String Function()? newClientId,
    Duration? pollInterval = AppConfig.chatPollInterval,
    SharedPost? replyTo,
    CompassRepository? compass,
  }) : assert(
         (conversationId == null) != (withUserId == null),
         'Pass exactly one of conversationId and withUserId.',
       ),
       _repository = repository,
       _media = media,
       _profiles = profiles,
       _compass = compass,
       _me = me,
       _clock = clock ?? DateTime.now,
       _newClientId = newClientId ?? const Uuid().v4,
       super(ChatThreadState(quote: replyTo)) {
    _updates = _repository.updates.listen((_) => unawaited(refresh()));
    if (pollInterval != null) {
      _poll = Timer.periodic(pollInterval, (_) => unawaited(refresh()));
    }
  }

  final ChatRepository _repository;
  final MediaRepository? _media;
  final ProfileRepository? _profiles;

  /// Openers; null when Use Compass is off.
  final CompassRepository? _compass;
  final UserSummary _me;
  final DateTime Function() _clock;
  final String Function() _newClientId;
  final String? conversationId;
  final String? withUserId;
  late final StreamSubscription<void> _updates;
  Timer? _poll;
  bool _refreshing = false;
  DateTime? _lastTypingSent;

  /// How often "typing…" is sent while the student keeps typing.
  static const Duration typingEvery = Duration(seconds: 4);

  String? get _openId => state.conversation?.id ?? conversationId;

  /// Opens the conversation and loads its latest messages.
  Future<void> load() async {
    final wasLoaded = state.status == ChatThreadStatus.loaded;
    // A post being replied to stays until it is sent or dropped.
    final quote = state.quote;
    if (!wasLoaded) emit(ChatThreadState(quote: quote));
    try {
      final conversation = await _open();
      final page = await _repository.getMessages(conversation.id);
      if (isClosed) return;
      final pending = state.messages.where(
        (message) => message.delivery != MessageDelivery.sent,
      );
      emit(
        ChatThreadState(
          status: ChatThreadStatus.loaded,
          conversation: conversation,
          messages: _merge(page.messages, pending),
          olderCursor: page.olderCursor,
          typing: page.typing,
          pendingRequestFromMe: page.pendingRequestFromMe,
          pendingRequestId: page.pendingRequestId,
          quote: state.quote,
        ),
      );
      if (!state.awaitingMyAnswer) unawaited(_markRead());
      if (!wasLoaded) unawaited(_loadFirstContext());
    } catch (error) {
      if (isClosed) return;
      emit(
        wasLoaded
            ? state.copyWith(failure: () => asFailure(error))
            : ChatThreadState(
                status: ChatThreadStatus.failure,
                failure: asFailure(error),
                quote: quote,
              ),
      );
    }
  }

  Future<void> _loadFirstContext() async {
    final conversation = state.conversation;
    final other = conversation?.otherUser;
    final profiles = _profiles;
    if (profiles == null ||
        other == null ||
        conversation!.isGroup ||
        state.messages.any((m) => !m.isSystem)) {
      return;
    }
    try {
      final profile = await profiles.getProfile(other.id);
      if (isClosed) return;
      emit(
        state.copyWith(
          firstContext: () => FirstContext(
            firstName: profile.firstName.isNotEmpty
                ? profile.firstName
                : other.displayName,
            reasons: profile.sharedContext,
            arrivesAsRequest: !profile.followsMe,
          ),
        ),
      );
    } catch (_) {
      // The card is a nicety; the chat works without it.
    }
    await _loadOpeners(other.id);
  }

  /// Up to 3 Compass openers, only before your first message.
  Future<void> _loadOpeners(String otherId) async {
    final compass = _compass;
    if (compass == null || state.messages.any((m) => m.isMine && !m.isSystem)) {
      return;
    }
    try {
      final openers = await compass.openers(otherId);
      if (!isClosed) emit(state.copyWith(openers: openers.take(3).toList()));
    } catch (_) {
      // Openers are optional; the chat works without them.
    }
  }

  /// Mute or unmute this chat.
  Future<void> setMuted({required bool muted}) async {
    final id = _openId;
    if (id == null) return;
    try {
      final saved = await _repository.updateConversation(id, muted: muted);
      if (!isClosed) emit(state.copyWith(conversation: saved));
    } catch (error) {
      if (!isClosed) emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  /// Blocks the other student in a DM; the screen closes.
  Future<void> blockOther() async {
    final other = state.conversation?.otherUser;
    final profiles = _profiles;
    if (other == null || profiles == null) return;
    try {
      await profiles.block(other.id);
      if (!isClosed) emit(state.copyWith(left: true));
    } catch (error) {
      if (!isClosed) emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  /// The other person was blocked from a report: leave like Block does.
  void markBlocked() {
    if (!isClosed) emit(state.copyWith(left: true));
  }

  Future<Conversation> _open() {
    final shown = state.conversation;
    if (shown != null) return _repository.getConversation(shown.id);
    final userId = withUserId;
    if (userId != null) return _repository.openDirectConversation(userId);
    return _repository.getConversation(conversationId!);
  }

  /// Asks for anything new since the last message shown, and sends any
  /// message that failed for want of a connection.
  Future<void> refresh() async {
    final id = _openId;
    if (id == null || state.status != ChatThreadStatus.loaded || _refreshing) {
      return;
    }
    _refreshing = true;
    try {
      final lastId = _lastServerId();
      final results = await Future.wait<Object>([
        _repository.getMessages(id, afterId: lastId),
        _repository.getConversation(id),
      ]);
      if (isClosed) return;
      final page = results[0] as MessagePage;
      final conversation = results[1] as Conversation;
      final fresh = page.messages.where((m) => !_isShown(m)).toList();
      emit(
        state.copyWith(
          conversation: conversation,
          messages: fresh.isEmpty
              ? null
              : _merge(
                  [
                    ...state.messages.where(
                      (m) => m.delivery == MessageDelivery.sent,
                    ),
                    ...fresh,
                  ],
                  state.messages.where(
                    (m) => m.delivery != MessageDelivery.sent,
                  ),
                ),
          typing: page.typing,
          pendingRequestFromMe: () => page.pendingRequestFromMe,
          pendingRequestId: () => page.pendingRequestId,
          failure: () => null,
        ),
      );
      if (fresh.any((m) => !m.isMine) && !state.awaitingMyAnswer) {
        unawaited(_markRead());
      }
      await _resendQueued();
    } catch (_) {
      // Polling quietly tries again next time.
    } finally {
      _refreshing = false;
    }
  }

  String? _lastServerId() {
    for (final message in state.messages.reversed) {
      if (message.delivery == MessageDelivery.sent) return message.id;
    }
    return null;
  }

  bool _isShown(ChatMessage message) => state.messages.any(
    (m) =>
        m.id == message.id ||
        (message.clientId != null && m.clientId == message.clientId),
  );

  /// Server messages oldest first, then anything still on its way.
  List<ChatMessage> _merge(
    Iterable<ChatMessage> sent,
    Iterable<ChatMessage> local,
  ) {
    final byClient = {
      for (final m in sent)
        if (m.clientId != null) m.clientId,
    };
    return [
      ...sent,
      for (final m in local)
        if (!byClient.contains(m.clientId)) m,
    ];
  }

  Future<void> loadOlder() async {
    final id = _openId;
    final cursor = state.olderCursor;
    if (id == null || cursor == null || state.loadingOlder) return;
    emit(state.copyWith(loadingOlder: true));
    try {
      final page = await _repository.getMessages(id, beforeCursor: cursor);
      if (isClosed) return;
      final older = page.messages.where((m) => !_isShown(m));
      emit(
        state.copyWith(
          messages: [...older, ...state.messages],
          olderCursor: () => page.olderCursor,
          loadingOlder: false,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(loadingOlder: false, failure: () => asFailure(error)),
      );
    }
  }

  /// Shows [text] at once as "sending", then confirms it. If the send
  /// fails it stays, marked as not sent; a lost connection retries it on
  /// the next poll with the same client id, so it's never sent twice.
  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > AppConfig.chatMessageMaxLength) {
      return;
    }
    final quote = state.quote;
    if (quote != null) {
      // A reply to a post: the post goes with the message, once.
      emit(state.copyWith(quote: () => null));
      await _sendNew(
        OutgoingMessage(
          clientId: _newClientId(),
          type: MessageType.postShare,
          postId: quote.id,
          text: trimmed,
        ),
      );
      return;
    }
    await _sendNew(OutgoingMessage(clientId: _newClientId(), text: trimmed));
  }

  /// Drops the quoted post without sending it.
  void clearQuote() => emit(state.copyWith(quote: () => null));

  /// Uploads [bytes] privately, then sends it as a photo.
  /// [alt] is the optional "Describe this photo" text.
  Future<void> sendPhoto(
    Uint8List bytes, {
    String caption = '',
    String alt = '',
  }) async {
    final media = _media;
    if (media == null || state.conversation == null) return;
    try {
      final mediaId = await media.uploadPhoto(bytes, scope: MediaScope.private);
      if (isClosed) return;
      await _sendNew(
        OutgoingMessage(
          clientId: _newClientId(),
          type: MessageType.photo,
          text: caption.trim(),
          mediaId: mediaId,
          mediaAlt: cleanPhotoAlt(alt),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  /// Shares a post into this chat (spec F5).
  Future<void> sharePost(String postId) => _sendNew(
    OutgoingMessage(
      clientId: _newClientId(),
      type: MessageType.postShare,
      postId: postId,
    ),
  );

  final Map<String, OutgoingMessage> _outgoing = {};

  Future<void> _sendNew(OutgoingMessage outgoing) async {
    final conversation = state.conversation;
    if (conversation == null) return;
    _outgoing[outgoing.clientId] = outgoing;
    final local = ChatMessage(
      id: 'local_${outgoing.clientId}',
      conversationId: conversation.id,
      sender: _me,
      text: outgoing.text,
      sentAt: _clock(),
      isMine: true,
      clientId: outgoing.clientId,
      type: outgoing.type,
      photoAlt: outgoing.mediaAlt,
      delivery: MessageDelivery.sending,
    );
    emit(
      state.copyWith(
        messages: [...state.messages, local],
        sendFailure: () => null,
      ),
    );
    await _deliver(local);
  }

  /// Sends a message that failed again, with the same client id.
  Future<void> retry(String localId) async {
    final failed = _find(localId);
    if (failed == null || failed.delivery != MessageDelivery.failed) return;
    final sending = failed.copyWith(delivery: MessageDelivery.sending);
    _replace(localId, sending);
    await _deliver(sending);
  }

  /// Removes a message that failed to send.
  void discard(String localId) {
    final failed = _find(localId);
    if (failed == null || failed.delivery != MessageDelivery.failed) return;
    _outgoing.remove(failed.clientId);
    emit(
      state.copyWith(
        messages: [
          for (final message in state.messages)
            if (message.id != localId) message,
        ],
      ),
    );
  }

  final Set<String> _queued = {};

  Future<void> _resendQueued() async {
    for (final message in state.messages.toList()) {
      if (message.delivery == MessageDelivery.failed &&
          _queued.remove(message.id)) {
        await retry(message.id);
      }
    }
  }

  Future<void> _deliver(ChatMessage local) async {
    final outgoing =
        _outgoing[local.clientId] ??
        OutgoingMessage(clientId: local.clientId ?? '', text: local.text);
    try {
      final sent = await _repository.sendMessage(
        local.conversationId,
        outgoing,
      );
      if (isClosed) return;
      _outgoing.remove(outgoing.clientId);
      // A poll may already have brought it in.
      if (state.messages.any((m) => m.id == sent.id)) {
        emit(
          state.copyWith(
            messages: [
              for (final m in state.messages)
                if (m.id != local.id) m,
            ],
          ),
        );
      } else {
        _replace(local.id, sent);
      }
      if (state.conversation?.requestSent == false &&
          state.conversation?.isGroup == false) {
        // The server may have made this a request; pick that up.
        unawaited(refresh());
      }
    } catch (error) {
      if (isClosed) return;
      final failure = asFailure(error);
      if (failure is NetworkFailure) _queued.add(local.id);
      _replace(local.id, local.copyWith(delivery: MessageDelivery.failed));
      emit(state.copyWith(sendFailure: () => failure));
    }
  }

  /// Tells the others you're typing, at most every [typingEvery].
  Future<void> typing() async {
    final id = _openId;
    final now = _clock();
    final last = _lastTypingSent;
    if (id == null ||
        state.awaitingMyAnswer ||
        (last != null && now.difference(last) < typingEvery)) {
      return;
    }
    _lastTypingSent = now;
    try {
      await _repository.sendTyping(id);
    } catch (_) {
      // Typing is a nicety; ignore failures.
    }
  }

  /// Deletes your own message for everyone.
  Future<void> deleteMessage(String messageId) async {
    final id = _openId;
    final message = _find(messageId);
    if (id == null || message == null) return;
    _replace(messageId, _deletedCopy(message));
    try {
      await _repository.deleteMessage(id, messageId);
    } catch (error) {
      if (isClosed) return;
      _replace(messageId, message);
      emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  ChatMessage _deletedCopy(ChatMessage m) => ChatMessage(
    id: m.id,
    conversationId: m.conversationId,
    sender: m.sender,
    text: '',
    sentAt: m.sentAt,
    isMine: m.isMine,
    clientId: m.clientId,
    type: m.type,
    deleted: true,
  );

  /// Accepts the request this chat is: the composer opens.
  Future<void> acceptRequest() async {
    final requestId = state.pendingRequestId;
    if (requestId == null) return;
    try {
      await _repository.acceptRequest(requestId);
      if (isClosed) return;
      emit(
        state.copyWith(
          pendingRequestFromMe: () => null,
          pendingRequestId: () => null,
        ),
      );
      unawaited(_markRead());
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  /// Deletes the request this chat is; the screen closes.
  Future<void> deleteRequest() async {
    final requestId = state.pendingRequestId;
    if (requestId == null) return;
    try {
      await _repository.deleteRequest(requestId);
      if (isClosed) return;
      emit(state.copyWith(requestHandled: true));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(sendFailure: () => asFailure(error)));
    }
  }

  ChatMessage? _find(String id) {
    for (final message in state.messages) {
      if (message.id == id) return message;
    }
    return null;
  }

  void _replace(String id, ChatMessage replacement) {
    emit(
      state.copyWith(
        messages: [
          for (final message in state.messages)
            message.id == id ? replacement : message,
        ],
      ),
    );
  }

  Future<void> _markRead() async {
    final id = _openId;
    if (id == null) return;
    try {
      await _repository.markRead(id);
    } catch (_) {
      // Harmless: the unread dot simply stays until the next visit.
    }
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    unawaited(_updates.cancel());
    return super.close();
  }
}
