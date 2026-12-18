enum SyncFailureKind { offline, timeout, server, invalidResponse, unknown }

class SyncRemoteException implements Exception {
  const SyncRemoteException({required this.kind, required this.message});

  final SyncFailureKind kind;
  final String message;

  @override
  String toString() => 'SyncRemoteException($kind): $message';
}

class VisitPersistenceException implements Exception {
  const VisitPersistenceException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'VisitPersistenceException: $message';
}
