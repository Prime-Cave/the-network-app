import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/analytics/analytics.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';

enum NotificationsStatus { loading, loaded, failure }

class NotificationsState extends Equatable {
  const NotificationsState({
    this.status = NotificationsStatus.loading,
    this.items = const [],
    this.nextCursor,
    this.failure,
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  final NotificationsStatus status;
  final List<AppNotification> items;

  /// Null once the last page has been loaded.
  final String? nextCursor;

  /// Why the first page failed to load.
  final Failure? failure;

  final bool isLoadingMore;

  /// Why the most recent "View More" failed. Shown inline with a retry.
  final Failure? loadMoreFailure;

  bool get hasMore => nextCursor != null;

  @override
  List<Object?> get props => [
    status,
    items,
    nextCursor,
    failure,
    isLoadingMore,
    loadMoreFailure,
  ];
}

/// Loads the notifications list one page at a time.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(
    this._repository, {
    this.pageSize = AppConfig.notificationsPageSize,
    Analytics? analytics,
  }) : _analytics = analytics,
       super(const NotificationsState());

  final NotificationRepository _repository;
  final Analytics? _analytics;
  final int pageSize;

  /// Loads the first page, replacing whatever is shown.
  Future<void> load() async {
    if (state.items.isEmpty) {
      emit(const NotificationsState());
    }
    try {
      final page = await _repository.getNotifications(limit: pageSize);
      if (isClosed) {
        return;
      }
      emit(
        NotificationsState(
          status: NotificationsStatus.loaded,
          items: page.items,
          nextCursor: page.nextCursor,
        ),
      );
      // The list above keeps its unread highlights for this visit; the server
      // is told they have now been seen.
      unawaited(_markAllRead());
    } catch (error) {
      if (isClosed) {
        return;
      }
      if (state.status == NotificationsStatus.loaded) {
        // A failed refresh keeps the list that is already on screen.
        return;
      }
      emit(
        NotificationsState(
          status: NotificationsStatus.failure,
          failure: asFailure(error),
        ),
      );
    }
  }

  /// Appends the next page ("View More").
  Future<void> loadMore() async {
    final cursor = state.nextCursor;
    if (cursor == null || state.isLoadingMore) {
      return;
    }
    emit(_withPaging(isLoadingMore: true));
    try {
      final page = await _repository.getNotifications(
        limit: pageSize,
        cursor: cursor,
      );
      if (isClosed) {
        return;
      }
      emit(
        NotificationsState(
          status: NotificationsStatus.loaded,
          items: [...state.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(_withPaging(isLoadingMore: false, failure: asFailure(error)));
    }
  }

  NotificationsState _withPaging({
    required bool isLoadingMore,
    Failure? failure,
  }) {
    return NotificationsState(
      status: state.status,
      items: state.items,
      nextCursor: state.nextCursor,
      isLoadingMore: isLoadingMore,
      loadMoreFailure: failure,
    );
  }

  /// The student tapped [notification] to open what it's about.
  void opened(AppNotification notification) {
    _analytics?.track('notification_opened', {'type': notification.type.api});
  }

  Future<void> _markAllRead() async {
    try {
      await _repository.markAllRead();
    } catch (_) {
      // Not worth interrupting the user: it is retried on the next visit.
    }
  }
}
