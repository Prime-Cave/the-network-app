import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';

/// The report sheet's steps (spec F13.1).
enum ReportStep { reason, bullying, details, done }

class ReportState extends Equatable {
  const ReportState({
    this.step = ReportStep.reason,
    this.reason,
    this.aimedAt = AimedAt.me,
    this.block = true,
    this.hideAuthor = true,
    this.details = '',
    this.sending = false,
    this.receipt,
    this.failure,
  });

  final ReportStep step;
  final ReportReason? reason;
  final AimedAt aimedAt;

  /// Bullying step: "Block @user" and "Hide their posts from me", both on.
  final bool block;
  final bool hideAuthor;
  final String details;
  final bool sending;
  final ReportReceipt? receipt;
  final Failure? failure;

  bool get detailsOk {
    final length = details.trim().length;
    return length >= reportDetailsMin && length <= reportDetailsMax;
  }

  ReportState copyWith({
    ReportStep? step,
    ReportReason? reason,
    AimedAt? aimedAt,
    bool? block,
    bool? hideAuthor,
    String? details,
    bool? sending,
    ReportReceipt? receipt,
    Failure? Function()? failure,
  }) {
    return ReportState(
      step: step ?? this.step,
      reason: reason ?? this.reason,
      aimedAt: aimedAt ?? this.aimedAt,
      block: block ?? this.block,
      hideAuthor: hideAuthor ?? this.hideAuthor,
      details: details ?? this.details,
      sending: sending ?? this.sending,
      receipt: receipt ?? this.receipt,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [
    step,
    reason,
    aimedAt,
    block,
    hideAuthor,
    details,
    sending,
    receipt,
    failure,
  ];
}

/// Reporting a post, person, message or group (spec F13.1).
class ReportCubit extends Cubit<ReportState> {
  ReportCubit({
    required SafetyRepository safety,
    required this.target,
    required this.targetId,
    this.hasOwner = true,
  }) : _safety = safety,
       super(const ReportState());

  final SafetyRepository _safety;
  final ReportTarget target;
  final String targetId;

  /// Whether there's a person to block (not for a group or a Compass reply).
  final bool hasOwner;

  void chooseReason(ReportReason reason) =>
      emit(state.copyWith(reason: reason, failure: () => null));

  /// Bullying asks who it's aimed at; Something else asks what's wrong; the
  /// rest send at once.
  Future<void> next() async {
    final reason = state.reason;
    if (reason == null) return;
    switch (reason) {
      case ReportReason.bullying:
        emit(state.copyWith(step: ReportStep.bullying));
      case ReportReason.other:
        emit(state.copyWith(step: ReportStep.details));
      default:
        await send();
    }
  }

  void back() =>
      emit(state.copyWith(step: ReportStep.reason, failure: () => null));

  void setAimedAt(AimedAt aimedAt) => emit(state.copyWith(aimedAt: aimedAt));

  void setBlock(bool on) => emit(state.copyWith(block: on));

  void setHideAuthor(bool on) => emit(state.copyWith(hideAuthor: on));

  void setDetails(String text) => emit(state.copyWith(details: text));

  Future<void> send() async {
    final reason = state.reason;
    if (reason == null || state.sending) return;
    if (reason == ReportReason.other && !state.detailsOk) return;
    emit(state.copyWith(sending: true, failure: () => null));
    final bullying = reason == ReportReason.bullying;
    try {
      final receipt = await _safety.report(
        ReportRequest(
          target: target,
          targetId: targetId,
          reason: reason,
          aimedAt: bullying ? state.aimedAt : null,
          details: reason == ReportReason.other ? state.details.trim() : null,
          block: bullying && hasOwner && state.block,
          hideAuthor: bullying && hasOwner && state.hideAuthor,
        ),
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            sending: false,
            step: ReportStep.done,
            receipt: receipt,
          ),
        );
      }
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(sending: false, failure: () => asFailure(error)));
      }
    }
  }
}
