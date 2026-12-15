import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/media/domain/photo_alt.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';

enum IntentsStatus { loading, loaded, failure }

class CreatePostState extends Equatable {
  const CreatePostState({
    this.intentsStatus = IntentsStatus.loading,
    this.intents = const [],
    this.intent,
    this.text = '',
    this.photo,
    this.photoAlt = '',
    this.eventTitle = '',
    this.eventStartsAt,
    this.eventPlace = '',
    this.submitting = false,
    this.problem,
    this.failure,
    this.created,
    this.nudge,
    this.helping = false,
    this.suggestion,
    this.helpNote,
    this.allowComments = true,
  });

  final IntentsStatus intentsStatus;
  final List<PostIntent> intents;

  /// The picked tag, or null.
  final PostIntent? intent;
  final String text;

  /// The photo's bytes, already scaled down by the picker.
  final Uint8List? photo;

  /// "Describe this photo" (optional, WCAG 1.1.1).
  final String photoAlt;
  final String eventTitle;
  final DateTime? eventStartsAt;
  final String eventPlace;
  final bool submitting;

  /// What's wrong with the draft, shown after Post is tapped.
  final String? problem;
  final Failure? failure;

  /// Set once posted; the screen closes.
  final CreatedPost? created;

  /// The anti-bullying nudge is showing (spec F4 step 3), and who raised
  /// it.
  final NudgeSource? nudge;

  /// Help me write is asking Compass (spec F4, F12).
  final bool helping;

  /// "Allow comments", on by default (owner decision, 13 November).
  final bool allowComments;

  /// Compass's version of the draft, for the student to use or dismiss.
  final String? suggestion;

  /// What Compass said instead of a draft (a refusal, or "try again").
  final String? helpNote;

  bool get showsEvent => intent?.takesEvent ?? false;

  NewEvent? get event {
    final startsAt = eventStartsAt;
    if (!showsEvent || startsAt == null) return null;
    return NewEvent(title: eventTitle, startsAt: startsAt, place: eventPlace);
  }

  bool get canPost => !submitting && (text.trim().isNotEmpty || photo != null);

  CreatePostState copyWith({
    IntentsStatus? intentsStatus,
    List<PostIntent>? intents,
    PostIntent? Function()? intent,
    String? text,
    Uint8List? Function()? photo,
    String? photoAlt,
    String? eventTitle,
    DateTime? Function()? eventStartsAt,
    String? eventPlace,
    bool? submitting,
    String? Function()? problem,
    Failure? Function()? failure,
    CreatedPost? Function()? created,
    NudgeSource? Function()? nudge,
    bool? helping,
    String? Function()? suggestion,
    String? Function()? helpNote,
    bool? allowComments,
  }) {
    return CreatePostState(
      intentsStatus: intentsStatus ?? this.intentsStatus,
      intents: intents ?? this.intents,
      intent: intent != null ? intent() : this.intent,
      text: text ?? this.text,
      photo: photo != null ? photo() : this.photo,
      photoAlt: photoAlt ?? this.photoAlt,
      eventTitle: eventTitle ?? this.eventTitle,
      eventStartsAt: eventStartsAt != null
          ? eventStartsAt()
          : this.eventStartsAt,
      eventPlace: eventPlace ?? this.eventPlace,
      submitting: submitting ?? this.submitting,
      problem: problem != null ? problem() : this.problem,
      failure: failure != null ? failure() : this.failure,
      created: created != null ? created() : this.created,
      nudge: nudge != null ? nudge() : this.nudge,
      helping: helping ?? this.helping,
      suggestion: suggestion != null ? suggestion() : this.suggestion,
      helpNote: helpNote != null ? helpNote() : this.helpNote,
      allowComments: allowComments ?? this.allowComments,
    );
  }

  @override
  List<Object?> get props => [
    intentsStatus,
    intents,
    intent,
    text,
    photo,
    photoAlt,
    eventTitle,
    eventStartsAt,
    eventPlace,
    submitting,
    problem,
    failure,
    created,
    nudge,
    helping,
    suggestion,
    helpNote,
    allowComments,
  ];
}

/// Create a post (spec F4).
class CreatePostCubit extends Cubit<CreatePostState> {
  CreatePostCubit({
    required PostRepository posts,
    required MediaRepository media,
    SafetyRepository? safety,
    CompassRepository? compass,
    String initialText = '',
    String? initialIntentId,
    DateTime Function()? clock,
  }) : _posts = posts,
       _media = media,
       _safety = safety,
       _compass = compass,
       _initialIntentId = initialIntentId,
       _clock = clock ?? DateTime.now,
       super(CreatePostState(text: initialText));

  final PostRepository _posts;
  final MediaRepository _media;

  /// The on-device word list (spec F4 step 1). Without it only the server
  /// checks.
  final SafetyRepository? _safety;

  /// Help me write; null hides it (Use Compass is off).
  final CompassRepository? _compass;

  /// A tag to pick once the tags load (a Compass draft's).
  final String? _initialIntentId;
  final DateTime Function() _clock;

  bool get canHelp => _compass != null;

  /// The photo uploaded before a nudge, so Send for review doesn't upload
  /// it twice.
  String? _uploadedMediaId;
  Uint8List? _uploadedBytes;

  /// The photo's long edge and JPEG quality before upload (spec F4).
  static const int photoMaxEdge = 1600;
  static const int photoQuality = 80;

  Future<void> loadIntents() async {
    // Fetch the word list now, so the check on Post is instant.
    unawaited(_wordList());
    emit(state.copyWith(intentsStatus: IntentsStatus.loading));
    try {
      final intents = await _posts.getIntents();
      if (!isClosed) {
        final preset = intents
            .where((i) => i.id == _initialIntentId)
            .firstOrNull;
        emit(
          state.copyWith(
            intentsStatus: IntentsStatus.loaded,
            intents: intents,
            intent: preset == null || state.intent != null
                ? null
                : () => preset,
          ),
        );
      }
    } catch (_) {
      // Posting works without a tag.
      if (!isClosed) {
        emit(state.copyWith(intentsStatus: IntentsStatus.failure));
      }
    }
  }

  /// Picks a tag; picking it again clears it.
  void toggleIntent(PostIntent intent) {
    final same = state.intent?.id == intent.id;
    emit(
      state.copyWith(intent: () => same ? null : intent, problem: () => null),
    );
  }

  void setText(String text) {
    // Changing the words after a nudge counts as editing it.
    if (state.nudge != null) _logNudge(NudgeOutcome.edited);
    emit(state.copyWith(text: text, problem: () => null, nudge: () => null));
  }

  /// Help me write: Compass suggests a tighter draft; nothing changes
  /// until the student uses it (spec F4, F12).
  Future<void> helpMeWrite() async {
    final compass = _compass;
    if (compass == null || state.helping) return;
    emit(
      state.copyWith(
        helping: true,
        suggestion: () => null,
        helpNote: () => null,
      ),
    );
    try {
      final reply = await compass.ask(
        'Help me write',
        context: CompassRequestContext(
          screen: CompassSource.create,
          draft: state.text.trim().isEmpty ? null : state.text.trim(),
          intentId: state.intent?.id,
        ),
      );
      if (isClosed) return;
      final draft = reply.blocks.whereType<CompassDraft>().firstOrNull;
      final note = reply.blocks.whereType<CompassText>().lastOrNull;
      emit(
        state.copyWith(
          helping: false,
          suggestion: () => draft?.text,
          helpNote: () => draft == null ? note?.text : null,
        ),
      );
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            helping: false,
            helpNote: () => asFailure(error).message,
          ),
        );
      }
    }
  }

  /// "Use this": the suggestion replaces the draft, to edit as usual.
  void useSuggestion() {
    final suggestion = state.suggestion;
    if (suggestion == null) return;
    setText(suggestion);
    emit(state.copyWith(suggestion: () => null));
  }

  void dismissSuggestion() =>
      emit(state.copyWith(suggestion: () => null, helpNote: () => null));

  /// "Edit post" on the nudge card.
  void editAfterNudge() {
    if (state.nudge == null) return;
    _logNudge(NudgeOutcome.edited);
    emit(state.copyWith(nudge: () => null));
  }

  /// "Send for review" on the nudge card: held, invisible to others, and
  /// queued for a moderator (spec F4 step 4).
  Future<void> sendForReview() async {
    if (state.nudge == null || state.submitting) return;
    _logNudge(NudgeOutcome.sentForReview);
    await submit(sendForReview: true);
  }

  /// The screen is closing. A nudge still showing was abandoned.
  void abandon() {
    if (state.nudge != null) _logNudge(NudgeOutcome.abandoned);
  }

  void _logNudge(NudgeOutcome outcome) {
    final source = state.nudge ?? NudgeSource.device;
    unawaited(_safety?.logNudge(outcome, source));
  }

  Future<WordList> _wordList() async {
    final safety = _safety;
    if (safety == null) return WordList.empty;
    try {
      return await safety.getWordList();
    } catch (_) {
      // Offline or failing: the server still checks.
      return WordList.empty;
    }
  }

  void setPhoto(Uint8List bytes) =>
      emit(state.copyWith(photo: () => bytes, problem: () => null));

  void setAllowComments(bool allow) =>
      emit(state.copyWith(allowComments: allow));

  void removePhoto() => emit(state.copyWith(photo: () => null, photoAlt: ''));

  void setPhotoAlt(String alt) => emit(state.copyWith(photoAlt: alt));

  void setEventTitle(String title) =>
      emit(state.copyWith(eventTitle: title, problem: () => null));

  void setEventStartsAt(DateTime startsAt) =>
      emit(state.copyWith(eventStartsAt: () => startsAt, problem: () => null));

  void setEventPlace(String place) =>
      emit(state.copyWith(eventPlace: place, problem: () => null));

  /// Checks, uploads the photo, and posts. The screen closes on [created].
  /// A post that might hurt someone shows the nudge instead (spec F4).
  Future<void> submit({bool sendForReview = false}) async {
    if (state.submitting) return;
    final problem = postDraftProblem(
      text: state.text,
      hasPhoto: state.photo != null,
      intent: state.intent,
      // Null while no date is picked, so the check asks for one.
      event: state.event,
      now: _clock(),
    );
    if (problem != null) {
      emit(state.copyWith(problem: () => problem));
      return;
    }
    emit(state.copyWith(submitting: true, failure: () => null));
    if (!sendForReview) {
      final event = state.event;
      final words = await _wordList();
      if (isClosed) return;
      // The photo's description is public too, so it's checked with the post.
      final alt = state.photo == null ? null : state.photoAlt;
      final checked = [state.text, ?event?.title, ?event?.place, ?alt];
      if (words.flags(checked.join('\n'))) {
        emit(
          state.copyWith(submitting: false, nudge: () => NudgeSource.device),
        );
        return;
      }
    }
    try {
      final mediaId = await _uploadPhoto();
      final created = await _posts.createPost(
        NewPost(
          text: state.text.trim(),
          intentId: state.intent?.id,
          mediaId: mediaId,
          mediaAlt: mediaId == null ? null : cleanPhotoAlt(state.photoAlt),
          event: state.event,
          sendForReview: sendForReview,
          commentsOff: !state.allowComments,
        ),
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            submitting: false,
            created: () => created,
            nudge: () => null,
          ),
        );
      }
    } on ValidationFailure catch (failure) {
      if (isClosed) return;
      // The server's classifier caught what the word list didn't.
      if (failure.code == 'nudge' && !sendForReview) {
        emit(
          state.copyWith(submitting: false, nudge: () => NudgeSource.server),
        );
      } else {
        emit(state.copyWith(submitting: false, failure: () => failure));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(submitting: false, failure: () => asFailure(error)),
        );
      }
    }
  }

  Future<String?> _uploadPhoto() async {
    final bytes = state.photo;
    if (bytes == null) return null;
    if (identical(bytes, _uploadedBytes)) return _uploadedMediaId;
    final id = await _media.uploadPhoto(bytes);
    _uploadedBytes = bytes;
    _uploadedMediaId = id;
    return id;
  }
}
