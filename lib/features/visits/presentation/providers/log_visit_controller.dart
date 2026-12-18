import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/local_day.dart';
import '../../domain/entities/visit.dart';
import '../../domain/services/sync_service.dart';
import 'sync_controller.dart';
import 'visit_providers.dart';

final logVisitControllerProvider =
    AsyncNotifierProvider<LogVisitController, void>(LogVisitController.new);

class LogVisitController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<Visit> saveVisit({
    required String shopName,
    required VisitOutcome outcome,
    required String note,
  }) async {
    state = const AsyncLoading<void>();

    final createdAt = ref.read(clockProvider)();
    final visit = Visit(
      id: ref.read(uuidProvider).v4(),
      shopName: shopName.trim(),
      outcome: outcome,
      note: note.trim(),
      createdAt: createdAt,
      localDay: LocalDay.format(createdAt),
      syncStatus: VisitSyncStatus.pending,
    );

    try {
      await ref.read(visitRepositoryProvider).saveVisit(visit);
      state = const AsyncData<void>(null);
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .synchronize(SyncTrigger.afterSave),
      );
      return visit;
    } on Object catch (error, stackTrace) {
      state = AsyncError<void>(error, stackTrace);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
