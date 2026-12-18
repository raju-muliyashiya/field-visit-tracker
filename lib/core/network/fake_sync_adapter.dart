import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

enum FakeSyncOutcome { success, serverError, connectionError, timeout }

class FakeSyncConfig {
  const FakeSyncConfig({
    this.delay = const Duration(milliseconds: 650),
    this.failFirstRequests = 0,
    this.alwaysFail = false,
    this.timeout = false,
  });

  factory FakeSyncConfig.fromEnvironment() {
    const delayMilliseconds = int.fromEnvironment(
      'FAKE_SYNC_DELAY_MS',
      defaultValue: 650,
    );
    const failFirstRequests = int.fromEnvironment(
      'FAKE_SYNC_FAIL_FIRST',
      defaultValue: 0,
    );
    const alwaysFail = bool.fromEnvironment('FAKE_SYNC_ALWAYS_FAIL');
    const timeout = bool.fromEnvironment('FAKE_SYNC_TIMEOUT');

    return FakeSyncConfig(
      delay: Duration(milliseconds: delayMilliseconds),
      failFirstRequests: failFirstRequests,
      alwaysFail: alwaysFail,
      timeout: timeout,
    );
  }

  final Duration delay;
  final int failFirstRequests;
  final bool alwaysFail;
  final bool timeout;
}

class FakeSyncAdapter implements HttpClientAdapter {
  FakeSyncAdapter({
    required FakeSyncConfig config,
    List<FakeSyncOutcome> script = const <FakeSyncOutcome>[],
  }) : _config = config,
       _script = Queue<FakeSyncOutcome>.from(script),
       _failuresRemaining = config.failFirstRequests;

  final FakeSyncConfig _config;
  final Queue<FakeSyncOutcome> _script;
  int _failuresRemaining;

  final Map<String, Map<String, Object?>> acceptedVisits =
      <String, Map<String, Object?>>{};

  bool networkAvailable = true;
  int requestCount = 0;
  int acceptedCount = 0;
  int duplicateRequestCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;

    if (!networkAvailable) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'No network connection is available.',
      );
    }

    if (options.method.toUpperCase() != 'POST' ||
        options.uri.path != '/visits') {
      return _jsonResponse(<String, Object?>{
        'message': 'Route not found',
      }, 404);
    }

    final payload = await _readPayload(requestStream, options.data);
    final id = payload['id'];
    final idempotencyKey = _headerValue(options, 'Idempotency-Key');
    if (id is! String || id.isEmpty || idempotencyKey != id) {
      return _jsonResponse(<String, Object?>{
        'message': 'A valid visit ID and idempotency key are required.',
      }, 400);
    }

    await _wait(options, cancelFuture);

    if (!networkAvailable) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'The network connection dropped during the request.',
      );
    }

    switch (_nextOutcome()) {
      case FakeSyncOutcome.serverError:
        return _jsonResponse(<String, Object?>{
          'message': 'The fake sync service is unavailable.',
        }, 503);
      case FakeSyncOutcome.connectionError:
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'The fake sync connection dropped.',
        );
      case FakeSyncOutcome.timeout:
        throw DioException.receiveTimeout(
          timeout: options.receiveTimeout ?? const Duration(seconds: 5),
          requestOptions: options,
        );
      case FakeSyncOutcome.success:
        final duplicate = acceptedVisits.containsKey(id);
        if (duplicate) {
          duplicateRequestCount++;
        } else {
          acceptedVisits[id] = payload;
          acceptedCount++;
        }
        return _jsonResponse(<String, Object?>{
          'accepted': true,
          'duplicate': duplicate,
          'id': id,
        }, 200);
    }
  }

  FakeSyncOutcome _nextOutcome() {
    if (_script.isNotEmpty) {
      return _script.removeFirst();
    }
    if (_failuresRemaining > 0) {
      _failuresRemaining--;
      return FakeSyncOutcome.serverError;
    }
    if (_config.timeout) {
      return FakeSyncOutcome.timeout;
    }
    if (_config.alwaysFail) {
      return FakeSyncOutcome.serverError;
    }
    return FakeSyncOutcome.success;
  }

  Future<Map<String, Object?>> _readPayload(
    Stream<Uint8List>? requestStream,
    Object? requestData,
  ) async {
    if (requestStream == null) {
      return _decodePayload(requestData);
    }

    final bytes = <int>[];
    await for (final chunk in requestStream) {
      bytes.addAll(chunk);
    }
    if (bytes.isEmpty) {
      return _decodePayload(requestData);
    }
    return _decodePayload(utf8.decode(bytes));
  }

  Map<String, Object?> _decodePayload(Object? data) {
    final decoded = switch (data) {
      final String text => jsonDecode(text),
      final Map<Object?, Object?> map => map,
      null => const <String, Object?>{},
      _ => jsonDecode(jsonEncode(data)),
    };
    if (decoded is! Map<Object?, Object?>) {
      return const <String, Object?>{};
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  String? _headerValue(RequestOptions options, String name) {
    for (final entry in options.headers.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) {
        return entry.value?.toString();
      }
    }
    return null;
  }

  Future<void> _wait(RequestOptions options, Future<void>? cancelFuture) {
    final completer = Completer<void>();
    Timer? timer;

    void complete() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }

    timer = Timer(_config.delay, complete);
    cancelFuture?.then((_) {
      if (completer.isCompleted) {
        return;
      }
      timer?.cancel();
      completer.completeError(
        DioException.requestCancelled(
          requestOptions: options,
          reason: 'The fake sync request was cancelled.',
        ),
      );
    });
    return completer.future;
  }

  ResponseBody _jsonResponse(Map<String, Object?> body, int statusCode) {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: const <String, List<String>>{
        'content-type': <String>['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
