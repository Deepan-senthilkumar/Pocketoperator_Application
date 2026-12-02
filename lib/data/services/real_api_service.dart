import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/api_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/dio_client.dart';
import '../models/agent_run_model.dart';
import '../models/api_response.dart';
import '../models/chat_request_model.dart';
import '../models/chat_response_model.dart';
import '../models/confirm_proposal_request_model.dart';
import '../models/confirm_proposal_response_model.dart';
import '../models/device_action_model.dart';
import '../models/health_response_model.dart';
import '../models/json_helpers.dart';
import '../models/order_model.dart';
import '../models/proposal_model.dart';
import 'api_service.dart';

/// Production REST API implementation communicating with the Node.js backend via Dio.
class RealApiService implements ApiService {
  RealApiService({DioClient? client}) : _client = client ?? DioClient();

  final DioClient _client;

  Options _sessionOptions(String sessionId, {Duration? receiveTimeout}) =>
      Options(
        headers: {'X-Session-Id': sessionId},
        receiveTimeout: receiveTimeout,
      );

  @override
  Future<HealthResponseModel> checkHealth() async {
    return _guard(() async {
      final response = await _client.dio.get<Object?>(ApiConstants.health);
      _throwIfHttpError(response);
      return ApiResponse.unwrap(
        response.data,
        (data) => HealthResponseModel.fromJson(
          JsonHelpers.asMap(data, field: 'health'),
        ),
        statusCode: response.statusCode,
      );
    });
  }

  @override
  Future<ChatResponseModel> sendChat(ChatRequestModel request) async {
    return _guard(() async {
      // Backend AGENT_TIMEOUT_MS defaults to 60s across multiple LLM steps.
      final chatReceiveTimeout = Duration(
        seconds: AppConfig.requestTimeoutSeconds < 65
            ? 65
            : AppConfig.requestTimeoutSeconds,
      );
      final response = await _client.dio.post<Object?>(
        ApiConstants.agentChat,
        data: request.toJson(),
        options: _sessionOptions(
          request.sessionId,
          receiveTimeout: chatReceiveTimeout,
        ),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(
        response.data,
        (data) =>
            ChatResponseModel.fromJson(JsonHelpers.asMap(data, field: 'chat')),
        statusCode: response.statusCode,
      );
    });
  }

  @override
  Future<ProposalModel> getProposal(
    String proposalId, {
    required String sessionId,
  }) async {
    return _guard(() async {
      final response = await _client.dio.get<Object?>(
        ApiConstants.proposalById(proposalId),
        queryParameters: {'sessionId': sessionId},
        options: _sessionOptions(sessionId),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(response.data, (data) {
        final map = JsonHelpers.asMap(data, field: 'proposal');
        final inner = JsonHelpers.asNullableMap(map['proposal']) ?? map;
        return ProposalModel.fromJson(inner);
      }, statusCode: response.statusCode);
    });
  }

  @override
  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId, {
    required ConfirmProposalRequestModel request,
  }) async {
    return _guard(() async {
      final response = await _client.dio.post<Object?>(
        ApiConstants.confirmProposal(proposalId),
        data: request.toJson(),
        options: _sessionOptions(request.sessionId),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(
        response.data,
        (data) => ConfirmProposalResponseModel.fromJson(
          JsonHelpers.asMap(data, field: 'confirm'),
        ),
        statusCode: response.statusCode,
      );
    });
  }

  @override
  Future<CancelProposalResponseModel> cancelProposal(
    String proposalId, {
    required String sessionId,
  }) async {
    return _guard(() async {
      final response = await _client.dio.post<Object?>(
        ApiConstants.cancelProposal(proposalId),
        data: {'sessionId': sessionId},
        options: _sessionOptions(sessionId),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(response.data, (data) {
        final map = JsonHelpers.asMap(data, field: 'cancel');
        final inner = JsonHelpers.asNullableMap(map['proposal']) ?? map;
        return CancelProposalResponseModel.fromJson(inner);
      }, statusCode: response.statusCode);
    });
  }

  @override
  Future<List<OrderModel>> getOrders({required String sessionId}) async {
    return _guard(() async {
      final response = await _client.dio.get<Object?>(
        ApiConstants.orders,
        queryParameters: {'sessionId': sessionId},
        options: _sessionOptions(sessionId),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(response.data, (data) {
        final List<dynamic> list;
        if (data is List) {
          list = data;
        } else {
          final map = JsonHelpers.asMap(data, field: 'orders');
          list = JsonHelpers.asList(
            map['orders'] ?? map['items'] ?? const [],
            field: 'orders',
          );
        }
        return list
            .map(
              (item) =>
                  OrderModel.fromJson(JsonHelpers.asMap(item, field: 'order')),
            )
            .toList();
      }, statusCode: response.statusCode);
    });
  }

  @override
  Future<OrderModel?> getLastOrder({required String sessionId}) async {
    return _guard(() async {
      final response = await _client.dio.get<Object?>(
        ApiConstants.lastOrder,
        queryParameters: {'sessionId': sessionId},
        options: _sessionOptions(sessionId),
      );
      if (response.statusCode == 404) {
        return null;
      }
      _throwIfHttpError(response);
      return ApiResponse.unwrap(response.data, (data) {
        if (data == null) return null;
        final map = JsonHelpers.asMap(data, field: 'lastOrder');
        final inner = map.containsKey('order')
            ? JsonHelpers.asNullableMap(map['order'])
            : map;
        return inner != null ? OrderModel.fromJson(inner) : null;
      }, statusCode: response.statusCode);
    });
  }

  @override
  Future<AgentRunModel> getRun(
    String runId, {
    required String sessionId,
  }) async {
    return _guard(() async {
      final response = await _client.dio.get<Object?>(
        ApiConstants.runById(runId),
        queryParameters: {'sessionId': sessionId},
        options: _sessionOptions(sessionId),
      );
      _throwIfHttpError(response);
      return ApiResponse.unwrap(response.data, (data) {
        final map = JsonHelpers.asMap(data, field: 'run');
        final inner =
            JsonHelpers.asNullableMap(map['run']) ??
            JsonHelpers.asNullableMap(map['trace']) ??
            map;
        return AgentRunModel.fromJson(inner);
      }, statusCode: response.statusCode);
    });
  }

  @override
  Future<void> reportDeviceAction(
    String runId, {
    required DeviceActionReportRequest request,
  }) async {
    if (request.orderId == null || request.orderId!.trim().isEmpty) {
      return;
    }
    return _guard(() async {
      final response = await _client.dio.post<Object?>(
        ApiConstants.runDeviceActions(runId),
        data: request.toBackendJson(),
        options: _sessionOptions(request.sessionId),
      );
      _throwIfHttpError(response);
      ApiResponse.unwrap(
        response.data,
        (_) => null,
        statusCode: response.statusCode,
      );
    });
  }

  void _throwIfHttpError(Response<Object?> response) {
    final status = response.statusCode ?? 500;
    if (status >= 200 && status < 300) return;

    final data = response.data;
    if (data is Map) {
      final mapped = _client.parseErrorPayload(
        data.map((k, v) => MapEntry(k.toString(), v)),
        statusCode: status,
      );
      if (mapped != null) throw mapped;
    }
    throw AppException(
      code: status == 409 ? 'STALE_PROPOSAL' : 'HTTP_ERROR',
      message: 'Backend request failed with HTTP $status.',
      statusCode: status,
      retryable: status >= 500,
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      throw _client.mapDioError(error);
    }
  }
}
