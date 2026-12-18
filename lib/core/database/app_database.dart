import 'package:sqflite_common/sqflite.dart';

class AppDatabase {
  AppDatabase({this.databasePath, this.databasePathResolver});

  static const String databaseName = 'fieldline_visits.db';
  static const int schemaVersion = 1;

  final String? databasePath;
  final Future<String> Function()? databasePathResolver;
  Future<Database>? _database;

  Future<Database> get database => _database ??= _open();

  Future<Database> _open() async {
    final resolvedPath = databasePath ?? await _resolveDatabasePath();
    return openDatabase(
      resolvedPath,
      version: schemaVersion,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
        if (resolvedPath != inMemoryDatabasePath) {
          await database.rawQuery('PRAGMA journal_mode = WAL');
        }
      },
      onCreate: (database, version) async {
        await _createSchema(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _createSchema(database);
        }
      },
    );
  }

  Future<String> _resolveDatabasePath() async {
    final resolver = databasePathResolver;
    if (resolver == null) {
      throw StateError('A database path or path resolver is required.');
    }
    return resolver();
  }

  static Future<void> _createSchema(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS visits (
        id TEXT PRIMARY KEY,
        shop_name TEXT NOT NULL CHECK(length(trim(shop_name)) > 0),
        outcome TEXT NOT NULL CHECK(
          outcome IN ('successful', 'follow_up_required', 'not_available', 'rejected')
        ),
        note TEXT NOT NULL DEFAULT '',
        created_at_ms INTEGER NOT NULL,
        local_day TEXT NOT NULL,
        sync_status TEXT NOT NULL CHECK(
          sync_status IN ('pending', 'synced', 'failed')
        ),
        retry_count INTEGER NOT NULL DEFAULT 0 CHECK(retry_count >= 0),
        last_sync_attempt_ms INTEGER,
        last_sync_error TEXT
      )
    ''');
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_visits_local_day '
      'ON visits(local_day, created_at_ms DESC)',
    );
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_visits_sync_status '
      'ON visits(sync_status, created_at_ms)',
    );
  }

  Future<void> close() async {
    final pendingDatabase = _database;
    _database = null;
    if (pendingDatabase == null) {
      return;
    }
    final database = await pendingDatabase;
    await database.close();
  }
}
