import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';

class FeedbackState extends Equatable {
  const FeedbackState({
    this.type = FeedbackType.bug,
    this.text = '',
    this.attach = true,
    this.sending = false,
    this.sent = false,
    this.items = const [],
    this.problem,
    this.failure,
  });

  final FeedbackType type;
  final String text;

  /// "Attach screen and app version", on by default (spec F14).
  final bool attach;
  final bool sending;

  /// Shows "Got it. Thank you." and the list.
  final bool sent;

  /// "Your feedback", newest first.
  final List<FeedbackItem> items;
  final String? problem;
  final Failure? failure;

  bool get canSend => !sending && text.trim().length >= feedbackMin;

  FeedbackState copyWith({
    FeedbackType? type,
    String? text,
    bool? attach,
    bool? sending,
    bool? sent,
    List<FeedbackItem>? items,
    String? Function()? problem,
    Failure? Function()? failure,
  }) {
    return FeedbackState(
      type: type ?? this.type,
      text: text ?? this.text,
      attach: attach ?? this.attach,
      sending: sending ?? this.sending,
      sent: sent ?? this.sent,
      items: items ?? this.items,
      problem: problem != null ? problem() : this.problem,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [
    type,
    text,
    attach,
    sending,
    sent,
    items,
    problem,
    failure,
  ];
}

/// The pilot Feedback sheet (spec F14).
class FeedbackCubit extends Cubit<FeedbackState> {
  FeedbackCubit({
    required FeedbackRepository feedback,
    required FeedbackContext context,
    Uint8List? screenshot,
    FeedbackType initialType = FeedbackType.bug,
  }) : _feedback = feedback,
       _context = context,
       _screenshot = screenshot,
       super(FeedbackState(type: initialType));

  final FeedbackRepository _feedback;
  final FeedbackContext _context;

  /// Taken before the sheet opened, so it shows the screen, not the sheet.
  final Uint8List? _screenshot;

  bool get hasScreenshot => _screenshot != null;

  void setType(FeedbackType type) =>
      emit(state.copyWith(type: type, problem: () => null));

  void setText(String text) =>
      emit(state.copyWith(text: text, problem: () => null));

  void setAttach(bool on) => emit(state.copyWith(attach: on));

  Future<void> send() async {
    if (state.sending) return;
    final problem = feedbackProblem(state.text);
    if (problem != null) {
      emit(state.copyWith(problem: () => problem));
      return;
    }
    emit(state.copyWith(sending: true, failure: () => null));
    try {
      final item = await _feedback.send(
        NewFeedback(
          type: state.type,
          text: state.text.trim(),
          context: state.attach ? _context : null,
          screenshot: state.attach ? _screenshot : null,
        ),
      );
      List<FeedbackItem> items;
      try {
        items = await _feedback.mine();
      } catch (_) {
        // Sent is what matters; the list is a bonus.
        items = [item];
      }
      if (!isClosed) {
        emit(state.copyWith(sending: false, sent: true, items: items));
      }
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(sending: false, failure: () => asFailure(error)));
      }
    }
  }
}
