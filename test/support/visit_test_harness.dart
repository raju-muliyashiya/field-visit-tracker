import 'package:dio/dio.dart';
import 'package:fieldline/core/database/app_database.dart';
import 'package:fieldline/core/network/fake_sync_adapter.dart';
import 'package:fieldline/features/visits/data/datasources/visit_local_datasource.dart';
import 'package:fieldline/features/visits/data/datasources/visit_remote_datasource.dart';
import 'package:fieldline/features/visits/data/repositories/visit_repository_impl.dart';
import 'package:fieldline/features/visits/domain/repositories/visit_repository.dart';
import 'package:fieldline/features/visits/domain/services/sync_service.dart';
import 'package:sqflite_common/sqflite.dart';

class VisitTestHarness {
  VisitTestHarness({
    List<FakeSyncOutcome> script = const <FakeSyncOutcome>[],
    Duration delay = Duration.zero,
    bool networkAvailable = true,
    DateTime Function()? clock,
    Future<bool> Function()? canSynchronize,
  }) : clock = clock ?? (() => DateTime(2026, 12, 19, 10, 30)) {
    database = AppDatabase(databasePath: inMemoryDatabasePath);
    localDataSource = VisitLocalDataSource(database);
    repository = VisitRepositoryImpl(localDataSource);
    adapter = FakeSyncAdapter(
      config: FakeSyncConfig(delay: delay),
      script: script,
    )..networkAvailable = networkAvailable;
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://fake.fieldline.local',
        connectTimeout: const Duration(seconds: 2),
        receiveTimeout: const Duration(seconds: 2),
      ),
    )..httpClientAdapter = adapter;
    remoteDataSource = VisitRemoteDataSource(dio);
    syncService = SyncService(
      repository: repository,
      remoteDataSource: remoteDataSource,
      clock: this.clock,
      enableAutomaticRetry: false,
      canSynchronize: canSynchronize,
    );
  }

  late final AppDatabase database;
  late final VisitLocalDataSource localDataSource;
  late final VisitRepository repository;
  late final FakeSyncAdapter adapter;
  late final Dio dio;
  late final VisitRemoteDataSource remoteDataSource;
  late final SyncService syncService;
  final DateTime Function() clock;

  Future<void> dispose() async {
    syncService.dispose();
    dio.close(force: true);
    await localDataSource.dispose();
    await database.close();
  }
}
