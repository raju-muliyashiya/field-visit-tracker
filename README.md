# Fieldline

Fieldline is an offline-first Flutter application for field agents who record small-shop visits throughout the day. Every visit is written to SQLite before any synchronization attempt, so saving does not depend on network availability.

The project implements the ID8NXt **Works without signal** assignment with two screens, local persistence, foreground synchronization, deterministic failure simulation, Riverpod state management, GoRouter navigation and automated database and synchronization tests.

## Features

- Saves a visit locally before starting synchronization.
- Keeps all visit content after failed requests and application restarts.
- Shows only visits recorded during the current local calendar day.
- Persists pending, synced and failed states.
- Uses UUIDs as database keys and remote idempotency keys.
- Runs one synchronization worker at a time.
- Retries failed requests with bounded backoff.
- Triggers synchronization at startup, on connectivity changes, on resume, after save and on manual action.
- Simulates a remote endpoint through a Dio adapter with no server or internet requirement.
- Provides a responsive Material 3 interface with explicit loading, empty, error and synchronization states.

## Screens and workflow

### Today's Visits

The dashboard shows the Fieldline header, current date, today's visit total, a synchronization summary and the newest-first visit list. Each card displays the shop name, outcome, optional note preview, local visit time and synchronization status.

Pull-to-refresh and the synchronization panel both trigger a manual sync. The synchronization counts cover all stored visits, so a failed visit from an earlier day remains visible for retry even though the list only contains today's visits.

### Log a Visit

The form contains Shop Name, Outcome and Note.

1. The form validates the input.
2. The controller generates a UUID and creates a pending visit.
3. SQLite stores the visit immediately.
4. The dashboard stream reads the new row from SQLite.
5. The application returns to the dashboard and confirms the local save.
6. Synchronization starts without blocking navigation.

The save path never waits for a network request.

## Technology stack

| Purpose | Package or tool |
|---|---|
| Framework | Flutter |
| Language | Dart |
| Navigation | `go_router` |
| State management | `flutter_riverpod` |
| Local database | Official `sqflite` plugin over SQLite |
| Shared database contract | `sqflite_common` |
| Network client | `dio` |
| Connectivity monitoring | `connectivity_plus` |
| Unique IDs | `uuid` |
| Date formatting | `intl` |
| Database path | `path` and `path_provider` |
| Automated tests | `flutter_test` and `test` |
| Host SQLite test factory | `sqflite_common_ffi` |

The project was built with Flutter 3.47.9 and Dart 3.13.7.

## Architecture

```mermaid
flowchart LR
  UI[Flutter screens] --> Providers[Riverpod providers]
  Providers --> Repository[VisitRepository]
  Repository --> SQLite[(SQLite)]
  SQLite --> Changes[Local change stream]
  Changes --> Providers
  Providers --> Sync[SyncService]
  Sync --> Repository
  Sync --> Dio[Dio remote data source]
  Dio --> Fake[Fake sync adapter]
```

The code follows a feature-first structure with a small shared core.

- Presentation widgets depend on Riverpod providers and domain entities.
- Providers coordinate repositories, controllers and lifecycle services.
- The repository exposes durable local operations and maps SQLite models to entities.
- The local data source owns SQL, transactions and change notifications.
- The remote data source owns Dio requests and response validation.
- `SyncService` owns remote attempts, status transitions and retry scheduling.

Detailed implementation decisions are documented in [PLAN.md](PLAN.md). Visual specifications are documented in [DESIGN.md](DESIGN.md).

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
    errors/
    network/
    theme/
    utils/
    widgets/
  features/visits/
    data/
      datasources/
      models/
      repositories/
    domain/
      entities/
      repositories/
      services/
    presentation/
      providers/
      screens/
      widgets/
test/
  features/visits/
    data/
    domain/
    presentation/
  support/
```

## State management

Riverpod is the only application state-management solution.

- `todayVisitsProvider` streams today's rows from SQLite.
- `syncCountsProvider` streams status counts across all stored rows.
- `currentDayProvider` refreshes the local-day query at rollover and resume.
- `logVisitControllerProvider` performs local save orchestration.
- `syncControllerProvider` exposes synchronization progress and results.
- `syncCoordinatorProvider` owns connectivity and application lifecycle listeners.

Text controllers, focus nodes and form validation remain local to the form widget. Persistence and synchronization logic stay outside widgets.

## SQLite strategy

SQLite is the single source of truth for recorded visits. The UI never renders a remote response directly. Remote success only changes the stored synchronization status.

The `visits` table stores these values.

| Field | Purpose |
|---|---|
| `id` | UUID primary key and idempotency key |
| `shop_name` | Required shop name |
| `outcome` | Stored outcome value |
| `note` | Optional note |
| `created_at_ms` | Creation instant |
| `local_day` | Local calendar date captured at creation |
| `sync_status` | Pending, synced or failed |
| `retry_count` | Failed attempt count |
| `last_sync_attempt_ms` | Most recent attempt instant |
| `last_sync_error` | Latest short failure message |

`local_day` is stored separately from the epoch timestamp. Today's query filters on that value, avoiding errors caused by converting UTC timestamps to local time during filtering.

The database uses schema version 1, indexes for day and status queries, transactions for inserts, foreign-key enforcement and WAL for file-backed databases. Production resolves the database path in the application support directory. Tests use in-memory and temporary file databases.

The data layer imports `sqflite_common`, the shared API used by the official `sqflite` plugin. On Android and iOS, the registered plugin supplies the native database factory. Tests replace that factory with `sqflite_common_ffi`, and the `sqlite3` hook is configured to use the operating system SQLite library instead of downloading a precompiled binary.

## Offline-first implementation

The local save path is deliberately short.

1. Validate the form.
2. Generate a UUID.
3. Create a pending entity with the current local day.
4. Insert it into SQLite.
5. Notify local stream listeners.
6. Navigate back to the dashboard.
7. Start synchronization asynchronously.

A network failure cannot prevent or roll back a successful local save. Failed synchronization preserves the complete row and changes only synchronization metadata.

## Synchronization and retry

`SyncService` keeps one in-flight future. Concurrent startup, lifecycle, connectivity, save and manual triggers join that worker instead of creating parallel requests.

Each run performs these steps.

1. Load pending and failed candidates.
2. Send a `POST /visits` request with the UUID in the payload and `Idempotency-Key` header.
3. Mark the row synced only after a validated success response.
4. Preserve the row and mark it failed after any request or response failure.

Automatic backoff delays are 2, 4, 8 and 16 seconds. A scheduled retry chain allows at most five attempts. Manual, startup, resume, connectivity and after-save triggers can retry failed rows beyond that scheduled cap.

`connectivity_plus` only supplies network-type changes. It does not prove internet access, so the request result remains authoritative.

## Fake endpoint

`FakeSyncAdapter` is a Dio `HttpClientAdapter` installed on a client with the base URL `https://fake.fieldline.local`. It intercepts requests in-process and does not use DNS, sockets or an external server.

The adapter performs these actions.

- Accepts `POST /visits`.
- Requires a non-empty visit UUID and a matching `Idempotency-Key` header.
- Simulates configurable network latency.
- Fails if simulated connectivity is unavailable before or after the delay.
- Returns deterministic success, HTTP, connection or timeout outcomes.
- Stores accepted payloads by UUID in memory.
- Returns a duplicate success for a repeated UUID without accepting another visit.

### Simulating failures

Use compile-time Dart defines when running the application.

```sh
flutter run --dart-define=FAKE_SYNC_ALWAYS_FAIL=true
flutter run --dart-define=FAKE_SYNC_FAIL_FIRST=2
flutter run --dart-define=FAKE_SYNC_TIMEOUT=true
flutter run --dart-define=FAKE_SYNC_DELAY_MS=2000
```

| Define | Behavior |
|---|---|
| `FAKE_SYNC_DELAY_MS` | Sets simulated request latency |
| `FAKE_SYNC_FAIL_FIRST` | Fails the first N requests with HTTP 503 |
| `FAKE_SYNC_ALWAYS_FAIL` | Fails every request with HTTP 503 |
| `FAKE_SYNC_TIMEOUT` | Returns a receive-timeout error |

Turning off device connectivity also makes the adapter unavailable after `connectivity_plus` reports `ConnectivityResult.none`. Tests can provide an explicit `FakeSyncOutcome` script for deterministic sequences.

## Prerequisites

- Flutter SDK with Dart 3.13 or newer.
- Android Studio and an Android SDK for Android builds.
- Xcode and CocoaPods tooling for iOS builds.
- A simulator, emulator or physical device for launch verification.
- No backend service or API credentials.

## Installation

```sh
flutter pub get
dart format .
flutter analyze
flutter test
```

The checked-in `pubspec.lock` records the resolved package versions.

## Run the application

```sh
flutter run
```

For a specific device, list targets and pass the device ID.

```sh
flutter devices
flutter run -d <device-id>
```

## Run tests

Run the complete Flutter test suite.

```sh
flutter test
```

The database and synchronization suites can also run without Flutter's widget test harness.

```sh
dart test test/features/visits/data/visit_local_database_test.dart \
  test/features/visits/domain/sync_service_test.dart \
  --reporter expanded
```

All test suites initialize `sqflite_common_ffi` before opening databases. Widget tests still require `flutter test`.

The test suites cover persistence, local-day filtering, restart safety, duplicate UUID rejection, global status counts, synchronization success and failure, retry recovery, idempotency, offline preservation, connection loss during a request and concurrent triggers.

Widget tests cover required-field validation and the local save-to-dashboard flow.

## Verification recorded for this delivery

- `flutter pub get` resolved the official hosted `sqflite 2.4.8`, `sqflite_android 2.4.8` and `sqflite_darwin 2.4.6` packages.
- `flutter pub get` also resolved `sqflite_common 2.5.19` and the test-only `sqflite_common_ffi 2.4.8` package.
- `dart format .` completed.
- `flutter analyze --no-pub` reported no issues with the official package setup.
- The database and synchronization suites passed with 16 tests against official `sqflite`, `sqflite_common` and `sqflite_common_ffi`.
- `flutter build bundle --no-pub` completed successfully with the official package setup.
- `flutter build apk --debug --no-pub` could not run Gradle because the required Gradle 9.3.1 distribution was unavailable and network access is blocked.
- `flutter test` could not load any test file because the sandbox blocks the loopback socket required by Flutter's test harness.
- The widget tests and a real Android or iOS launch were not executed in this environment.
- `flutter doctor` could not start ADB because its socket listener is blocked, and Xcode reported missing required components.

## Known limitations

- Mobile device behavior has not been verified.
- The fake endpoint keeps accepted UUIDs in memory. Its duplicate detection resets when the application process restarts.
- Synchronization runs only while the application is in the foreground.
- Connectivity events report a network type and cannot prove end-to-end internet access.
- The application is single-device and does not implement remote conflict resolution.
- Authentication, maps, photos, analytics and a real backend are intentionally outside the assignment scope.

## Improvements with additional time

The first improvement would be running device-level integration tests for save, kill-and-restart, offline retry and status recovery with official `sqflite`. After that, a persistent fake endpoint or a contract-tested real backend would allow idempotency and restart behavior to be verified across process boundaries.
