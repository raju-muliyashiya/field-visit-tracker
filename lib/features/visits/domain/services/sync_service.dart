import 'dart:async';

import '../../../../core/errors/app_exceptions.dart';
import '../../data/datasources/visit_remote_datasource.dart';
import '../repositories/visit_repository.dart';

enum SyncTrigger {
  startup,
  connectivity,
  resume,
  afterSave,
  manual,
  scheduledRetry,
}

typedef SyncAvailabilityCheck = Future<bool> Function();

class SyncResult {
  const SyncResult({
    required this.attempted,
    required this.synced,
    required this.failed,
    required this.finishedAt,
    required this.message,
  });

  final int attempted;
  final int synced;
  final int failed;
  final DateTime finishedAt;
  final String message;

  bool get hasFailures => failed > 0;
}

class SyncService {
  SyncService({
    required this.repository,
    required this.remoteDataSource,
    required this.clock,
    this.maxAutomaticAttempts = 5,
    this.retryBaseDelay = const Duration(seconds: 2),
    this.enableAutomaticRetry = true,
    this.onScheduledRetry,
    this.canSynchronize,
  });

  final VisitRepository repository;
  final VisitRemoteDataSource remoteDataSource;
  final DateTime Function() clock;
  final int maxAutomaticAttempts;
  final Duration retryBaseDelay;
  final bool enableAutomaticRetry;
  final void Function(SyncTrigger trigger)? onScheduledRetry;
  final SyncAvailabilityCheck? canSynchronize;

  Future<SyncResult>? _inFlight;
  Timer? _retryTimer;
  bool _disposed = false;

  bool get isSynchronizing => _inFlight != null;

  Future<SyncResult> synchronize({required SyncTrigger trigger}) {
    final active = _inFlight;
    if (active != null) {
      return active;
    }

    final future = _synchronize(trigger);
    _inFlight = future;
    future.then<void>(
      (_) => _clearInFlight(future),
      onError: (Object error, StackTrace stackTrace) {
        _clearInFlight(future);
      },
    );
    return future;
  }

  Future<SyncResult> _synchronize(SyncTrigger trigger) async {
    if (!await _isAvailable()) {
      return SyncResult(
        attempted: 0,
        synced: 0,
        failed: 0,
        finishedAt: clock(),
        message: 'Offline. Visits will sync when a connection returns.',
      );
    }

    final candidates = await repository.getSyncCandidates(
      maxRetryCount: trigger == SyncTrigger.scheduledRetry
          ? maxAutomaticAttempts
          : null,
    );

    var attempted = 0;
    var synced = 0;
    var failed = 0;
    final failedRetryCounts = <int>[];

    for (final visit in candidates) {
      attempted++;
      final attemptedAt = clock();
      try {
        await remoteDataSource.syncVisit(visit);
      } on SyncRemoteException catch (error) {
        await repository.markFailed(visit.id, error.message, attemptedAt);
        failed++;
        failedRetryCounts.add(visit.retryCount + 1);
        continue;
      } on Object {
        await repository.markFailed(
          visit.id,
          'The visit could not be synchronized.',
          attemptedAt,
        );
        failed++;
        failedRetryCounts.add(visit.retryCount + 1);
        continue;
      }

      await repository.markSynced(visit.id, attemptedAt);
      synced++;
    }

    if (enableAutomaticRetry) {
      _scheduleRetry(failedRetryCounts);
    }

    return SyncResult(
      attempted: attempted,
      synced: synced,
      failed: failed,
      finishedAt: clock(),
      message: _messageFor(attempted, synced, failed),
    );
  }

  void _scheduleRetry(List<int> failedRetryCounts) {
    if (_disposed) {
      return;
    }

    final eligible = failedRetryCounts
        .where((count) => count < maxAutomaticAttempts)
        .toList(growable: false);
    if (eligible.isEmpty) {
      return;
    }

    final highestCount = eligible.reduce(
      (current, next) => next > current ? next : current,
    );
    final exponent = (highestCount - 1).clamp(0, 3).toInt();
    final delay = retryBaseDelay * (1 << exponent);

    _retryTimer?.cancel();
    _retryTimer = Timer(delay, _runScheduledRetry);
  }

  Future<void> _runScheduledRetry() async {
    if (_disposed || !await _isAvailable()) {
      return;
    }
    final callback = onScheduledRetry;
    if (callback == null) {
      unawaited(synchronize(trigger: SyncTrigger.scheduledRetry));
    } else {
      callback(SyncTrigger.scheduledRetry);
    }
  }

  Future<bool> _isAvailable() async {
    final check = canSynchronize;
    if (check == null) {
      return true;
    }
    try {
      return await check();
    } on Object {
      // Connectivity metadata is only a trigger. If it cannot be read, the
      // request result remains authoritative.
      return true;
    }
  }

  String _messageFor(int attempted, int synced, int failed) {
    if (attempted == 0) {
      return 'Everything is up to date.';
    }
    if (failed == 0) {
      return synced == 1 ? '1 visit synced.' : '$synced visits synced.';
    }
    return failed == 1
        ? '1 visit needs another attempt.'
        : '$failed visits need another attempt.';
  }

  void _clearInFlight(Future<SyncResult> future) {
    if (identical(_inFlight, future)) {
      _inFlight = null;
    }
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
  }
}
