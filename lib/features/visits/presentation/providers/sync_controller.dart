import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/connectivity_monitor.dart';
import '../../../../core/network/fake_sync_adapter.dart';
import '../../../../core/utils/local_day.dart';
import '../../domain/services/sync_service.dart';
import 'visit_providers.dart';

final connectivityMonitorProvider = Provider<ConnectivityMonitor>((ref) {
  return DeviceConnectivityMonitor(Connectivity());
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final connectivityMonitor = ref.watch(connectivityMonitorProvider);
  final fakeAdapter = ref.watch(fakeSyncAdapterProvider);
  final service = SyncService(
    repository: ref.watch(visitRepositoryProvider),
    remoteDataSource: ref.watch(visitRemoteDataSourceProvider),
    clock: ref.watch(clockProvider),
    onScheduledRetry: (trigger) {
      unawaited(ref.read(syncControllerProvider.notifier).synchronize(trigger));
    },
    canSynchronize: () async {
      try {
        final results = await connectivityMonitor.checkConnectivity();
        final available = !results.contains(ConnectivityResult.none);
        fakeAdapter.networkAvailable = available;
        return available;
      } on Object {
        // An unreadable network type must not prevent an HTTP attempt.
        fakeAdapter.networkAvailable = true;
        return true;
      }
    },
  );
  ref.onDispose(service.dispose);
  return service;
});

final syncControllerProvider =
    AsyncNotifierProvider<SyncController, SyncViewState>(SyncController.new);

class SyncViewState {
  const SyncViewState({this.lastResult});

  final SyncResult? lastResult;
}

class SyncController extends AsyncNotifier<SyncViewState> {
  @override
  FutureOr<SyncViewState> build() => const SyncViewState();

  Future<void> synchronize(SyncTrigger trigger) async {
    final service = ref.read(syncServiceProvider);
    if (!service.isSynchronizing) {
      state = const AsyncLoading<SyncViewState>();
    }

    try {
      final result = await service.synchronize(trigger: trigger);
      state = AsyncData<SyncViewState>(SyncViewState(lastResult: result));
    } on Object catch (error, stackTrace) {
      state = AsyncError<SyncViewState>(error, stackTrace);
    }
  }
}

final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final coordinator = AppSyncCoordinator(
    monitor: ref.watch(connectivityMonitorProvider),
    adapter: ref.watch(fakeSyncAdapterProvider),
    clock: ref.watch(clockProvider),
    onSync: (trigger) {
      return ref.read(syncControllerProvider.notifier).synchronize(trigger);
    },
    onDayChanged: ref.read(currentDayProvider.notifier).refresh,
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

abstract interface class SyncCoordinator {
  void start();

  void dispose();
}

class AppSyncCoordinator
    with WidgetsBindingObserver
    implements SyncCoordinator {
  AppSyncCoordinator({
    required this.monitor,
    required this.adapter,
    required this.clock,
    required this.onSync,
    required this.onDayChanged,
  });

  final ConnectivityMonitor monitor;
  final FakeSyncAdapter adapter;
  final DateTime Function() clock;
  final Future<void> Function(SyncTrigger trigger) onSync;
  final void Function() onDayChanged;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _dayTimer;
  bool _started = false;
  bool _disposed = false;

  @override
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = monitor.onConnectivityChanged.listen(
      _handleConnectivity,
      onError: (_) {},
    );
    _scheduleDayRollover();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _triggerSync(SyncTrigger.startup);
  }

  void _handleConnectivity(List<ConnectivityResult> results) {
    unawaited(_applyConnectivity(results, SyncTrigger.connectivity));
  }

  Future<void> _applyConnectivity(
    List<ConnectivityResult> results,
    SyncTrigger trigger,
  ) async {
    final available = !results.contains(ConnectivityResult.none);
    adapter.networkAvailable = available;
    if (available) {
      await _triggerSync(trigger);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _disposed) {
      return;
    }
    onDayChanged();
    unawaited(_triggerSync(SyncTrigger.resume));
  }

  Future<void> _triggerSync(SyncTrigger trigger) async {
    if (_disposed) {
      return;
    }
    try {
      await onSync(trigger);
    } on Object {
      // The sync controller stores failures for the dashboard to display.
    }
  }

  void _scheduleDayRollover() {
    if (_disposed) {
      return;
    }
    final now = clock();
    final nextDay = LocalDay.nextDay(now);
    final delay = nextDay.difference(now) + const Duration(milliseconds: 100);
    _dayTimer = Timer(delay, () {
      if (_disposed) {
        return;
      }
      onDayChanged();
      _scheduleDayRollover();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _dayTimer?.cancel();
    _dayTimer = null;
  }
}
