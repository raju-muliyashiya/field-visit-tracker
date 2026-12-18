# Fieldline implementation plan

## Project architecture

Fieldline uses a feature-first structure with a small shared core. The `visits` feature owns its entity, repository contract, SQLite and Dio data sources, synchronization service, Riverpod providers, screens and feature widgets. Widgets depend on providers and domain types. They do not call SQLite or Dio directly.

SQLite is the source of truth. Screens read through `VisitRepository`, and remote responses only update local synchronization metadata.

The application has two named routes.

- `/` shows today's locally stored visits.
- `/log-visit` shows the visit form.

## Folder structure

```text
lib/
  main.dart
  app/
    app.dart
    app_routes.dart
    router.dart
  core/
    database/
      app_database.dart
    errors/
      app_exceptions.dart
    network/
      connectivity_monitor.dart
      fake_sync_adapter.dart
    theme/
      app_colors.dart
      app_radii.dart
      app_spacing.dart
      app_text_styles.dart
      app_theme.dart
    utils/
      local_day.dart
    widgets/
      app_empty_state.dart
      app_error_state.dart
      app_loading_state.dart
      app_primary_button.dart
      app_text_field.dart
      section_header.dart
  features/
    visits/
      data/
        datasources/
          visit_local_datasource.dart
          visit_remote_datasource.dart
        models/
          visit_model.dart
        repositories/
          visit_repository_impl.dart
      domain/
        entities/
          visit.dart
        repositories/
          visit_repository.dart
        services/
          sync_service.dart
      presentation/
        providers/
          log_visit_controller.dart
          sync_controller.dart
          visit_providers.dart
        screens/
          log_visit_screen.dart
          today_visits_screen.dart
        widgets/
          sync_status_badge.dart
          sync_summary_card.dart
          visit_card.dart
test/
  features/visits/data/
  features/visits/domain/
  features/visits/presentation/
  support/
```

## Technology stack

| Purpose | Technology |
|---|---|
| Application runtime | Flutter and Dart |
| Navigation | `go_router` |
| State and dependency injection | `flutter_riverpod` |
| Local database API | `sqflite` |
| Shared database contract | `sqflite_common` |
| HTTP client | `dio` |
| Connectivity events | `connectivity_plus` |
| UUID generation | `uuid` |
| Date formatting | `intl` |
| Database path | `path` and `path_provider` |
| Tests | `flutter_test`, `test` and `sqflite_common_ffi` |

Package constraints are declared in `pubspec.yaml` and exact resolutions are recorded in `pubspec.lock`.

The application uses the official hosted `sqflite` package and its Android and Darwin platform plugins. The data layer imports the shared `sqflite_common` contract, which is the same global database factory used by the mobile plugins. `sqflite_common_ffi` is a test-only dependency that supplies a host SQLite factory for unit and widget tests.

## State management

Riverpod owns dependencies and asynchronous application state.

- `currentDayProvider` is a `Notifier` that stores the current local calendar day and refreshes at midnight, on resume and on pull-to-refresh.
- `todayVisitsProvider` is a `StreamProvider` that queries SQLite for the current local day whenever local data changes.
- `syncCountsProvider` is a `StreamProvider` that queries status counts across all stored visits.
- `syncControllerProvider` is an `AsyncNotifier` that exposes active synchronization and the latest result.
- `logVisitControllerProvider` is an `AsyncNotifier` that performs local persistence.
- `syncCoordinatorProvider` owns connectivity and lifecycle listeners and disposes them with the provider scope.

Form text, selection and touched state remain in the form widget because they are presentation state. UUID generation, persistence and synchronization stay outside the widget.

## Database schema

Database name is `fieldline_visits.db`. Schema version is `1`.

Table `visits`

| Column | SQLite type | Purpose |
|---|---|---|
| `id` | `TEXT PRIMARY KEY` | UUID and idempotency key |
| `shop_name` | `TEXT NOT NULL` | Required shop name |
| `outcome` | `TEXT NOT NULL` | Stored outcome value |
| `note` | `TEXT NOT NULL DEFAULT ''` | Optional note |
| `created_at_ms` | `INTEGER NOT NULL` | Creation instant in epoch milliseconds |
| `local_day` | `TEXT NOT NULL` | Local date captured at creation as `YYYY-MM-DD` |
| `sync_status` | `TEXT NOT NULL` | `pending`, `synced` or `failed` |
| `retry_count` | `INTEGER NOT NULL DEFAULT 0` | Failed synchronization attempts |
| `last_sync_attempt_ms` | `INTEGER` | Most recent attempt instant |
| `last_sync_error` | `TEXT` | Short diagnostic from the latest failure |

Indexes cover `local_day` with newest-first ordering and `sync_status` with creation ordering. `local_day` comes from the device clock when the visit is created. Today's query uses that stored value, so UTC conversion cannot move a visit into another calendar day.

The database enables foreign keys, enables WAL for file-backed databases and creates or migrates the schema through sqflite callbacks. `AppDatabase` accepts either an explicit path or a path resolver. Production uses the application support directory, while tests use in-memory and temporary file databases.

## Repository pattern

`VisitRepository` exposes local-first operations.

- `watchVisitsForDay(String localDay)`
- `watchSyncCounts()`
- `getVisitsForDay(String localDay)`
- `getSyncCounts()`
- `getVisit(String id)`
- `saveVisit(Visit visit)`
- `getSyncCandidates({int? maxRetryCount})`
- `markSynced(String id, DateTime attemptedAt)`
- `markFailed(String id, String message, DateTime attemptedAt)`

`VisitRepositoryImpl` maps between domain entities and SQLite models and wraps local failures in `VisitPersistenceException`. The remote data source is used only by `SyncService`, so the repository remains focused on durable local state.

## Navigation

`app/router.dart` defines named GoRouter routes outside screen widgets. The dashboard pushes the form route so system back returns to the dashboard. The form pops for cancellation. A successful save replaces the form with the dashboard route and leaves a snackbar confirming the local save.

## Offline-first data flow

1. The form validates input.
2. The controller creates a UUID and a `Visit` with `pending` status.
3. The repository inserts the row into SQLite inside a transaction.
4. The local data source emits a change.
5. The dashboard stream queries SQLite and displays the visit.
6. The controller returns to the dashboard and starts synchronization without blocking navigation.

No network request is part of the save path. A failed insert stays on the form and shows a retryable message.

## Synchronization and retry

`SyncService` uses one in-flight future. Concurrent triggers join that future instead of starting another worker.

1. Read eligible `pending` and `failed` rows from SQLite.
2. Send the visit through Dio with its UUID as the payload ID and `Idempotency-Key` header.
3. Mark `synced`, recording the attempt instant, only after a confirmed success response.
4. On timeout, connection failure, HTTP failure or malformed response, mark `failed`, increment `retry_count`, preserve all visit content and store a short error.

Failed requests schedule bounded backoff delays of 2, 4, 8 and 16 seconds. A scheduled retry chain allows at most five attempts for a visit. Startup, resume, connectivity, after-save and manual triggers may retry failed rows beyond that scheduled cap.

Synchronization starts on application launch, when connectivity becomes available, when the application resumes, after a local save and on manual retry. Connectivity is only a trigger and a fake-endpoint availability signal because a network type does not prove internet access. The request result remains authoritative.

The fake endpoint is a Dio `HttpClientAdapter`. It validates the route, UUID and idempotency header, simulates latency, checks for a connection drop again after the delay and keeps accepted UUIDs in memory. Repeated UUIDs return a duplicate success without creating another accepted visit. Tests can script success, HTTP failure, connection failure and timeout outcomes.

Compile-time configuration supports these values.

- `FAKE_SYNC_DELAY_MS`
- `FAKE_SYNC_FAIL_FIRST`
- `FAKE_SYNC_ALWAYS_FAIL`
- `FAKE_SYNC_TIMEOUT`

## Error handling

- Local persistence errors become `VisitPersistenceException` and remain visible on the form.
- Synchronization failures are persisted and shown as failed status badges. Visit content is never removed or rewritten by a failed attempt.
- The dashboard continues to show SQLite data when synchronization fails.
- Stream failures produce a friendly error state or an inline reload banner when cached data exists.
- The sync controller converts technical failures into a short message that confirms local data remains safe.

## Testing strategy

- Database tests use isolated in-memory and temporary file databases. They verify insert, retrieval, every persisted field, local-day filtering, ordering, duplicate UUID rejection, status counts and restart persistence.
- Synchronization tests use the real repository and a scripted fake Dio adapter. They verify success, failure preservation, retry recovery, idempotency, duplicate prevention, offline behavior, connection loss during a request and concurrent single-flight behavior.
- Widget tests cover required-field validation and the local save-to-dashboard flow with provider overrides.
- `sqflite_test_setup.dart` initializes `sqflite_common_ffi` and assigns its factory before each test suite opens a database.
- The `sqlite3` build hook uses the operating system SQLite library for tests, avoiding a network download of a precompiled binary.
- Tests inject a fixed clock and never require real internet access.

## Implementation milestones

1. Create the Flutter shell and resolve dependencies.
2. Define theme tokens, reusable components and named routes.
3. Implement the database, model, entity and repository.
4. Implement the fake Dio endpoint and synchronization service.
5. Add Riverpod providers and lifecycle coordination.
6. Build both screens and their responsive states.
7. Add database, synchronization and widget tests.
8. Run formatting, analysis, tests and a compile-only bundle check, then document verified results and environment limits.
