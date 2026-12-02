import 'package:dio/dio.dart';

import '../../data/models/api_error_model.dart';
import '../../data/models/json_helpers.dart';
import '../../data/models/proposal_model.dart';
import '../config/app_config.dart';
import '../errors/app_exception.dart';

/// Shared Dio HTTP client configured for the Node.js Pocket Operator backend.
class DioClient {
  DioClient({Dio? dio})
    : dio =
          dio ??
          _buildDefaultDio();

  static Dio _buildDefaultDio() {
    final client = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.requestTimeout,
        receiveTimeout: AppConfig.requestTimeout,
        sendTimeout: AppConfig.requestTimeout,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    // When no explicit --dart-define=API_BASE_URL was passed, automatically try
    // the Android Emulator host alias (10.0.2.2) if 127.0.0.1 is unreachable.
    if (!AppConfig.hasCustomBaseUrl) {
      client.interceptors.add(
        InterceptorsWrapper(
          onError: (err, handler) async {
            final isConnIssue =
                err.type == DioExceptionType.connectionError ||
                err.type == DioExceptionType.connectionTimeout;
            final alreadyRetried =
                err.requestOptions.extra['_hostFallbackTried'] == true;
            if (isConnIssue &&
                !alreadyRetried &&
                client.options.baseUrl == 'http://127.0.0.1:3000') {
              const fallbackUrl = 'http://10.0.2.2:3000';
              err.requestOptions.extra['_hostFallbackTried'] = true;
              err.requestOptions.baseUrl = fallbackUrl;
              try {
                final response = await client.fetch<dynamic>(err.requestOptions);
                client.options.baseUrl = fallbackUrl;
                return handler.resolve(response);
              } catch (_) {
                // Keep original error if emulator alias is also unreachable.
              }
            }
            handler.next(err);
          },
        ),
      );
    }

    return client;
  }

  final Dio dio;

  /// Converts Dio transport errors or non-2xx HTTP payloads into typed [AppException].
  AppException mapDioError(Object error) {
    if (error is AppException) return error;

    if (error is DioException) {
      final responseData = error.response?.data;
      final statusCode = error.response?.statusCode;

      if (responseData is Map) {
        final mapped = parseErrorPayload(
          responseData.map((k, v) => MapEntry(k.toString(), v)),
          statusCode: statusCode,
        );
        if (mapped != null) return mapped;
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          return AppException(
            code: 'NETWORK_TIMEOUT',
            message:
                'Request timed out. Please check your connection and try again.',
            statusCode: statusCode,
            retryable: true,
          );
        case DioExceptionType.connectionError:
          return AppException(
            code: 'SERVER_UNAVAILABLE',
            message:
                'Unable to connect right now. Please check your connection and try again.',
            statusCode: statusCode,
            retryable: true,
          );
        case DioExceptionType.badCertificate:
          return const AppException(
            code: 'TLS_ERROR',
            message: 'Secure connection could not be verified. Please try again.',
            retryable: false,
          );
        case DioExceptionType.cancel:
          return const AppException(
            code: 'REQUEST_CANCELLED',
            message: 'The request was cancelled.',
            retryable: true,
          );
        case DioExceptionType.badResponse:
          return AppException(
            code: 'HTTP_ERROR',
            message: 'Unable to process your request right now. Please try again.',
            statusCode: statusCode,
            retryable: (statusCode ?? 500) >= 500,
          );
        case DioExceptionType.unknown:
          return AppException(
            code: 'CONNECTION_ERROR',
            message: 'Network error occurred. Please check your connection and try again.',
            statusCode: statusCode,
            retryable: true,
          );
      }
    }

    return const AppException(
      code: 'UNEXPECTED_ERROR',
      message: 'Something went wrong. Please try again.',
      retryable: false,
    );
  }

  /// Parses an HTTP error JSON payload into [AppException] when present.
  AppException? parseErrorPayload(Map<String, dynamic> map, {int? statusCode}) {
    final errorMap = JsonHelpers.asNullableMap(map['error']);
    if (errorMap == null && map['success'] != false) {
      return null;
    }

    final apiError = errorMap != null
        ? ApiErrorModel.fromJson(errorMap)
        : ApiErrorModel(
            code: statusCode == 409 ? 'STALE_PROPOSAL' : 'HTTP_ERROR',
            message:
                JsonHelpers.optionalString(map, 'message') ??
                'Request failed with status ${statusCode ?? 'unknown'}.',
            retryable: (statusCode ?? 500) >= 500,
          );

    ProposalModel? replacement;
    final replacementRaw =
        apiError.details?['replacementProposal'] ??
        JsonHelpers.asNullableMap(map['data'])?['replacementProposal'];
    final replacementMap = JsonHelpers.asNullableMap(replacementRaw);
    if (replacementMap != null) {
      replacement = ProposalModel.fromJson(replacementMap);
    }

    return AppException(
      code: apiError.code,
      message: apiError.message,
      statusCode: statusCode,
      retryable: apiError.retryable,
      details: apiError.details,
      replacementProposal: replacement,
    );
  }
}
