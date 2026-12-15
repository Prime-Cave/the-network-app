import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';

enum LoadStatus { loading, loaded, failure }

// ------------------------------------------------------------------ queue

class QueueState extends Equatable {
  const QueueState({
    this.status = LoadStatus.loading,
    this.closed = false,
    this.items = const [],
    this.nextPage,
    this.failure,
  });

  final LoadStatus status;

  /// Showing handled reports instead of open ones.
  final bool closed;
  final List<QueuedReport> items;
  final int? nextPage;
  final Failure? failure;

  QueueState copyWith({
    LoadStatus? status,
    bool? closed,
    List<QueuedReport>? items,
    int? Function()? nextPage,
    Failure? Function()? failure,
  }) {
    return QueueState(
      status: status ?? this.status,
      closed: closed ?? this.closed,
      items: items ?? this.items,
      nextPage: nextPage != null ? nextPage() : this.nextPage,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [status, closed, items, nextPage, failure];
}

/// The report queue (spec F13.3).
class QueueCubit extends Cubit<QueueState> {
  QueueCubit(this._repository) : super(const QueueState());

  final ModerationRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, failure: () => null));
    try {
      final page = await _repository.queue(closed: state.closed);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: LoadStatus.loaded,
          items: page.items,
          nextPage: () => page.nextPage,
        ),
      );
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LoadStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  Future<void> loadMore() async {
    final next = state.nextPage;
    if (next == null || state.status != LoadStatus.loaded) return;
    try {
      final page = await _repository.queue(closed: state.closed, page: next);
      if (isClosed) return;
      emit(
        state.copyWith(
          items: [...state.items, ...page.items],
          nextPage: () => page.nextPage,
        ),
      );
    } catch (_) {
      // The list stays; scrolling again retries.
    }
  }

  Future<void> showClosed({required bool closed}) async {
    if (closed == state.closed) return;
    emit(state.copyWith(closed: closed, items: const []));
    await load();
  }
}

// ------------------------------------------------------------------ detail

class ReportDetailState extends Equatable {
  const ReportDetailState({
    this.status = LoadStatus.loading,
    this.detail,
    this.acting = false,
    this.result,
    this.failure,
    this.actionFailure,
  });

  final LoadStatus status;
  final ReportDetail? detail;
  final bool acting;

  /// Set once an action went through; the screen closes.
  final ActionResult? result;
  final Failure? failure;
  final Failure? actionFailure;

  ReportDetailState copyWith({
    LoadStatus? status,
    ReportDetail? detail,
    bool? acting,
    ActionResult? result,
    Failure? Function()? failure,
    Failure? Function()? actionFailure,
  }) {
    return ReportDetailState(
      status: status ?? this.status,
      detail: detail ?? this.detail,
      acting: acting ?? this.acting,
      result: result ?? this.result,
      failure: failure != null ? failure() : this.failure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    detail,
    acting,
    result,
    failure,
    actionFailure,
  ];
}

/// One report, opened for review.
class ReportDetailCubit extends Cubit<ReportDetailState> {
  ReportDetailCubit(this._repository, this.reportId)
    : super(const ReportDetailState());

  final ModerationRepository _repository;
  final String reportId;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, failure: () => null));
    try {
      final detail = await _repository.detail(reportId);
      if (!isClosed) {
        emit(state.copyWith(status: LoadStatus.loaded, detail: detail));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LoadStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  Future<void> act(
    ModeratorAction action, {
    int? durationDays,
    String note = '',
  }) async {
    if (state.acting) return;
    emit(state.copyWith(acting: true, actionFailure: () => null));
    try {
      final result = await _repository.act(
        reportId,
        action,
        durationDays: durationDays,
        note: note,
      );
      if (!isClosed) emit(state.copyWith(acting: false, result: result));
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(acting: false, actionFailure: () => asFailure(error)),
        );
      }
    }
  }
}

// ------------------------------------------------------------------ feedback

class InboxState extends Equatable {
  const InboxState({
    this.status = LoadStatus.loading,
    this.type,
    this.inbox = const FeedbackInbox(items: []),
    this.failure,
    this.actionFailure,
  });

  final LoadStatus status;

  /// The type filter; null for all.
  final FeedbackType? type;
  final FeedbackInbox inbox;
  final Failure? failure;
  final Failure? actionFailure;

  InboxState copyWith({
    LoadStatus? status,
    FeedbackType? Function()? type,
    FeedbackInbox? inbox,
    Failure? Function()? failure,
    Failure? Function()? actionFailure,
  }) {
    return InboxState(
      status: status ?? this.status,
      type: type != null ? type() : this.type,
      inbox: inbox ?? this.inbox,
      failure: failure != null ? failure() : this.failure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
    );
  }

  @override
  List<Object?> get props => [status, type, inbox, failure, actionFailure];
}

/// The feedback inbox (spec F14).
class InboxCubit extends Cubit<InboxState> {
  InboxCubit(this._repository) : super(const InboxState());

  final ModerationRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading, failure: () => null));
    try {
      final inbox = await _repository.feedback(type: state.type);
      if (!isClosed) {
        emit(state.copyWith(status: LoadStatus.loaded, inbox: inbox));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LoadStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  Future<void> filter(FeedbackType? type) async {
    emit(state.copyWith(type: () => type));
    await load();
  }

  /// Planned and Shipped tell the student (spec F14, F15).
  Future<void> setStatus(String id, FeedbackStatus status) async {
    try {
      final updated = await _repository.updateFeedback(id, status: status);
      if (isClosed) return;
      emit(
        state.copyWith(
          inbox: FeedbackInbox(
            items: [
              for (final item in state.inbox.items)
                item.item.id == id ? updated : item,
            ],
            countsByType: state.inbox.countsByType,
            nextPage: state.inbox.nextPage,
          ),
          actionFailure: () => null,
        ),
      );
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
    }
  }
}

// ------------------------------------------------------------------ stats

class StatsState extends Equatable {
  const StatsState({
    this.status = LoadStatus.loading,
    this.rows = const [],
    this.failure,
  });

  final LoadStatus status;
  final List<PriorityStats> rows;
  final Failure? failure;

  @override
  List<Object?> get props => [status, rows, failure];
}

/// Time to first review by priority (spec F13.3 SLA dashboard).
class StatsCubit extends Cubit<StatsState> {
  StatsCubit(this._repository) : super(const StatsState());

  final ModerationRepository _repository;

  Future<void> load() async {
    emit(const StatsState());
    try {
      final rows = await _repository.stats();
      if (!isClosed) emit(StatsState(status: LoadStatus.loaded, rows: rows));
    } catch (error) {
      if (!isClosed) {
        emit(StatsState(status: LoadStatus.failure, failure: asFailure(error)));
      }
    }
  }
}
