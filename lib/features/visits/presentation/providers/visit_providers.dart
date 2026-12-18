import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/network/fake_sync_adapter.dart';
import '../../../../core/utils/local_day.dart';
import '../../data/datasources/visit_local_datasource.dart';
import '../../data/datasources/visit_remote_datasource.dart';
import '../../data/repositories/visit_repository_impl.dart';
import '../../domain/entities/visit.dart';
import '../../domain/repositories/visit_repository.dart';

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase(databasePathResolver: _resolveDatabasePath);
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

Future<String> _resolveDatabasePath() async {
  final directory = await getApplicationSupportDirectory();
  return path.join(directory.path, AppDatabase.databaseName);
}

final visitLocalDataSourceProvider = Provider<VisitLocalDataSource>((ref) {
  final dataSource = VisitLocalDataSource(ref.watch(appDatabaseProvider));
  ref.onDispose(() => unawaited(dataSource.dispose()));
  return dataSource;
});

final visitRepositoryProvider = Provider<VisitRepository>((ref) {
  return VisitRepositoryImpl(ref.watch(visitLocalDataSourceProvider));
});

final fakeSyncConfigProvider = Provider<FakeSyncConfig>((ref) {
  return FakeSyncConfig.fromEnvironment();
});

final fakeSyncAdapterProvider = Provider<FakeSyncAdapter>((ref) {
  return FakeSyncAdapter(config: ref.watch(fakeSyncConfigProvider));
});

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://fake.fieldline.local',
      connectTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      headers: const <String, Object?>{'Accept': 'application/json'},
    ),
  )..httpClientAdapter = ref.watch(fakeSyncAdapterProvider);
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

final visitRemoteDataSourceProvider = Provider<VisitRemoteDataSource>((ref) {
  return VisitRemoteDataSource(ref.watch(dioProvider));
});

final currentDayProvider = NotifierProvider<CurrentDayNotifier, String>(
  CurrentDayNotifier.new,
);

class CurrentDayNotifier extends Notifier<String> {
  @override
  String build() {
    return LocalDay.format(ref.watch(clockProvider)());
  }

  void refresh() {
    final nextDay = LocalDay.format(ref.read(clockProvider)());
    if (nextDay != state) {
      state = nextDay;
    }
  }
}

final todayVisitsProvider = StreamProvider<List<Visit>>((ref) {
  final localDay = ref.watch(currentDayProvider);
  return ref.watch(visitRepositoryProvider).watchVisitsForDay(localDay);
});

final syncCountsProvider = StreamProvider<VisitSyncCounts>((ref) {
  return ref.watch(visitRepositoryProvider).watchSyncCounts();
});
