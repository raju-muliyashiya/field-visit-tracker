import 'package:fieldline/core/network/fake_sync_adapter.dart';
import 'package:fieldline/features/visits/domain/entities/visit.dart';
import 'package:fieldline/features/visits/domain/services/sync_service.dart';
import 'package:test/test.dart';

import '../../../support/visit_fixture.dart';
import '../../../support/sqflite_test_setup.dart';
import '../../../support/visit_test_harness.dart';

void main() {
  initializeSqfliteForTests();

  group('Visit synchronization', () {
    late VisitTestHarness harness;

    tearDown(() async {
      await harness.dispose();
    });

    test('synchronizes a pending visit and marks it synced', () async {
      harness = VisitTestHarness();
      final visit = buildVisit(id: 'sync-success');
      await harness.repository.saveVisit(visit);

      final result = await harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );

      expect(result.attempted, 1);
      expect(result.synced, 1);
      expect(result.failed, 0);
      final stored = await harness.repository.getVisit(visit.id);
      expect(stored?.syncStatus, VisitSyncStatus.synced);
      expect(stored?.shopName, visit.shopName);
      expect(stored?.note, visit.note);
      expect(stored?.lastSyncAttempt, isNotNull);
      expect(harness.adapter.acceptedCount, 1);
    });

    test('preserves a visit and never marks it synced after failure', () async {
      harness = VisitTestHarness(
        script: const <FakeSyncOutcome>[FakeSyncOutcome.serverError],
      );
      final visit = buildVisit(id: 'sync-failure');
      await harness.repository.saveVisit(visit);

      final result = await harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );

      expect(result.failed, 1);
      final stored = await harness.repository.getVisit(visit.id);
      expect(stored?.syncStatus, VisitSyncStatus.failed);
      expect(stored?.syncStatus, isNot(VisitSyncStatus.synced));
      expect(stored?.shopName, visit.shopName);
      expect(stored?.outcome, visit.outcome);
      expect(stored?.note, visit.note);
      expect(stored?.retryCount, 1);
      expect(stored?.lastSyncError, isNotEmpty);
      expect(harness.adapter.acceptedCount, 0);
    });

    test('retries a failed visit and updates it to synced', () async {
      harness = VisitTestHarness(
        script: const <FakeSyncOutcome>[
          FakeSyncOutcome.serverError,
          FakeSyncOutcome.success,
        ],
      );
      final visit = buildVisit(id: 'sync-retry');
      await harness.repository.saveVisit(visit);

      await harness.syncService.synchronize(trigger: SyncTrigger.manual);
      final retryResult = await harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );

      expect(retryResult.synced, 1);
      final stored = await harness.repository.getVisit(visit.id);
      expect(stored?.syncStatus, VisitSyncStatus.synced);
      expect(stored?.retryCount, 1);
      expect(stored?.lastSyncError, isNull);
      expect(harness.adapter.requestCount, 2);
      expect(harness.adapter.acceptedCount, 1);
    });

    test('repeated synchronization does not create duplicate visits', () async {
      harness = VisitTestHarness();
      final visit = buildVisit(id: 'sync-once');
      await harness.repository.saveVisit(visit);

      await harness.syncService.synchronize(trigger: SyncTrigger.manual);
      final repeated = await harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );

      expect(repeated.attempted, 0);
      expect(harness.adapter.requestCount, 1);
      expect(harness.adapter.acceptedCount, 1);
      expect(
        await harness.repository.getVisitsForDay(visit.localDay),
        hasLength(1),
      );
    });

    test(
      'uses the UUID as an idempotency key for a repeated request',
      () async {
        harness = VisitTestHarness();
        final visit = buildVisit(id: 'idempotent-visit');
        await harness.repository.saveVisit(visit);
        await harness.syncService.synchronize(trigger: SyncTrigger.manual);

        final database = await harness.database.database;
        await database.rawUpdate(
          'UPDATE visits SET sync_status = ? WHERE id = ?',
          <Object?>['pending', visit.id],
        );

        final result = await harness.syncService.synchronize(
          trigger: SyncTrigger.manual,
        );

        expect(result.synced, 1);
        expect(harness.adapter.requestCount, 2);
        expect(harness.adapter.acceptedCount, 1);
        expect(harness.adapter.duplicateRequestCount, 1);
        expect(harness.adapter.acceptedVisits, hasLength(1));
        expect(
          (await harness.repository.getVisit(visit.id))?.syncStatus,
          VisitSyncStatus.synced,
        );
      },
    );

    test('keeps the visit failed when the network is unavailable', () async {
      harness = VisitTestHarness(networkAvailable: false);
      final visit = buildVisit(id: 'offline-visit');
      await harness.repository.saveVisit(visit);

      final result = await harness.syncService.synchronize(
        trigger: SyncTrigger.afterSave,
      );

      expect(result.failed, 1);
      final stored = await harness.repository.getVisit(visit.id);
      expect(stored?.syncStatus, VisitSyncStatus.failed);
      expect(stored?.shopName, visit.shopName);
      expect(stored?.retryCount, 1);
    });

    test(
      'does not attempt a pending visit while connectivity is offline',
      () async {
        harness = VisitTestHarness(canSynchronize: () async => false);
        final visit = buildVisit(id: 'known-offline');
        await harness.repository.saveVisit(visit);

        final result = await harness.syncService.synchronize(
          trigger: SyncTrigger.afterSave,
        );

        expect(result.attempted, 0);
        expect(result.message, contains('Offline'));
        expect(harness.adapter.requestCount, 0);
        final stored = await harness.repository.getVisit(visit.id);
        expect(stored?.syncStatus, VisitSyncStatus.pending);
        expect(stored?.retryCount, 0);
        expect(stored?.lastSyncAttempt, isNull);
      },
    );

    test(
      'preserves a visit when connectivity drops during a request',
      () async {
        harness = VisitTestHarness(delay: const Duration(milliseconds: 200));
        final visit = buildVisit(id: 'connection-drop');
        await harness.repository.saveVisit(visit);

        final synchronization = harness.syncService.synchronize(
          trigger: SyncTrigger.manual,
        );
        await Future<void>.delayed(Duration.zero);
        harness.adapter.networkAvailable = false;
        final result = await synchronization;

        expect(result.failed, 1);
        expect(harness.adapter.acceptedCount, 0);
        final stored = await harness.repository.getVisit(visit.id);
        expect(stored?.syncStatus, VisitSyncStatus.failed);
        expect(stored?.shopName, visit.shopName);
        expect(stored?.note, visit.note);
        expect(stored?.retryCount, 1);
      },
    );

    test('concurrent triggers share one synchronization worker', () async {
      harness = VisitTestHarness(delay: const Duration(milliseconds: 20));
      await harness.repository.saveVisit(buildVisit(id: 'concurrent-1'));
      await harness.repository.saveVisit(buildVisit(id: 'concurrent-2'));

      final first = harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );
      final second = harness.syncService.synchronize(
        trigger: SyncTrigger.manual,
      );

      expect(identical(first, second), isTrue);
      final results = await Future.wait(<Future<SyncResult>>[first, second]);

      expect(results, hasLength(2));
      expect(results.first.synced, 2);
      expect(results.last.synced, 2);
      expect(harness.adapter.requestCount, 2);
      expect(harness.adapter.acceptedCount, 2);
    });
  });
}
