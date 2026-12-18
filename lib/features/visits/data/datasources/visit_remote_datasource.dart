import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../../core/errors/app_exceptions.dart';
import '../../domain/entities/visit.dart';
import '../models/visit_model.dart';

class VisitRemoteDataSource {
  VisitRemoteDataSource(this._dio);

  final Dio _dio;

  Future<void> syncVisit(Visit visit) async {
    try {
      final response = await _dio.post<Object?>(
        '/visits',
        data: VisitModel.fromEntity(visit).toRemotePayload(),
        options: Options(
          headers: <String, Object?>{'Idempotency-Key': visit.id},
        ),
      );
      final responseData = response.data;
      final data = responseData is String
          ? jsonDecode(responseData)
          : responseData;
      if (data is! Map<Object?, Object?> ||
          data['accepted'] != true ||
          data['id'] != visit.id) {
        throw const SyncRemoteException(
          kind: SyncFailureKind.invalidResponse,
          message: 'The sync service returned an unexpected response.',
        );
      }
    } on SyncRemoteException {
      rethrow;
    } on DioException catch (error) {
      throw _mapDioException(error);
    } on FormatException {
      throw const SyncRemoteException(
        kind: SyncFailureKind.invalidResponse,
        message: 'The sync service returned an unreadable response.',
      );
    } on Object {
      throw const SyncRemoteException(
        kind: SyncFailureKind.unknown,
        message: 'The visit could not be synchronized.',
      );
    }
  }

  SyncRemoteException _mapDioException(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const SyncRemoteException(
        kind: SyncFailureKind.timeout,
        message: 'The sync request timed out.',
      ),
      DioExceptionType.connectionError ||
      DioExceptionType.badCertificate => const SyncRemoteException(
        kind: SyncFailureKind.offline,
        message: 'The sync service could not be reached.',
      ),
      DioExceptionType.badResponse => const SyncRemoteException(
        kind: SyncFailureKind.server,
        message: 'The sync service rejected the request.',
      ),
      DioExceptionType.cancel ||
      DioExceptionType.unknown => const SyncRemoteException(
        kind: SyncFailureKind.unknown,
        message: 'The visit could not be synchronized.',
      ),
    };
  }
}
