import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/features/notifications/domain/notification_repository.dart';

/// How many notifications are unread: drives the dot on the bell (F15).
/// A failed check keeps the last count; the dot is not worth an error.
class UnreadNotificationsCubit extends Cubit<int> {
  UnreadNotificationsCubit(this._repository) : super(0);

  final NotificationRepository _repository;

  Future<void> refresh() async {
    try {
      final count = await _repository.unreadCount();
      if (!isClosed) emit(count);
    } catch (_) {
      // Keep the last count.
    }
  }

  /// Opening the list marks everything read.
  void clear() => emit(0);
}
