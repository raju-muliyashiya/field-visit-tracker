import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fieldline/app/app.dart';
import 'package:fieldline/core/database/app_database.dart';
import 'package:fieldline/core/network/connectivity_monitor.dart';
import 'package:fieldline/core/network/fake_sync_adapter.dart';
import 'package:fieldline/features/visits/presentation/providers/sync_controller.dart';
import 'package:fieldline/features/visits/presentation/providers/visit_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqflite.dart';

import '../../../support/sqflite_test_setup.dart';

/// The real `connectivity_plus` platform channel never answers inside the
/// fake-async widget zone, which would stall the post-save synchronization.
class _OnlineConnectivityMonitor implements ConnectivityMonitor {
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream<List<ConnectivityResult>>.empty();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async {
    return const <ConnectivityResult>[ConnectivityResult.wifi];
  }
}

class _NoopSyncCoordinator implements SyncCoordinator {
  @override
  void dispose() {}

  @override
  void start() {}
}

/// Pumps frames until [isDone] becomes true.
///
/// Widget tests run in a fake-async zone, but `sqflite_common_ffi` completes
/// its database work through real asynchronous events. [WidgetTester.runAsync]
/// lets those completions through before the next frame is rendered, so the
/// dashboard can leave its loading state and settle into real content.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() isDone, {
  Duration step = const Duration(milliseconds: 20),
  int maxSteps = 250,
}) async {
  for (var attempt = 0; attempt < maxSteps; attempt++) {
    if (isDone()) {
      await tester.pump();
      return;
    }
    await tester.runAsync(() => Future<void>.delayed(step));
    // Advance fake time so page transitions and other animations progress.
    await tester.pump(step);
  }
  fail('The expected app state did not appear in time.');
}

bool _visible(Iterable<Element> matches) => matches.isNotEmpty;

void main() {
  initializeSqfliteForTests();

  testWidgets('validates required fields before saving', (tester) async {
    final database = AppDatabase(databasePath: inMemoryDatabasePath);
    final adapter = FakeSyncAdapter(
      config: const FakeSyncConfig(delay: Duration.zero),
    );

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(database),
            fakeSyncAdapterProvider.overrideWithValue(adapter),
            connectivityMonitorProvider.overrideWithValue(
              _OnlineConnectivityMonitor(),
            ),
            clockProvider.overrideWithValue(
              () => DateTime(2026, 12, 19, 10, 30),
            ),
            syncCoordinatorProvider.overrideWithValue(_NoopSyncCoordinator()),
          ],
          child: const FieldlineApp(),
        ),
      );

      await _pumpUntil(
        tester,
        () => _visible(find.text('No visits recorded yet').evaluate()),
      );

      await tester.tap(find.byKey(const Key('addVisitButton')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('saveVisitButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('saveVisitButton')));
      await tester.pump();

      expect(find.text('Enter a shop name.'), findsOneWidget);
      expect(find.text('Select an outcome.'), findsOneWidget);
      expect(find.text('Log a visit'), findsOneWidget);
    } finally {
      // The sqflite_ffi close never completes in the fake-async widget zone.
      await tester.runAsync(() => database.close());
    }
  });
}
