import 'device_action_model.dart';
import 'json_helpers.dart';
import 'order_model.dart';

/// Response payload from `POST /api/proposals/:id/confirm`.
class ConfirmProposalResponseModel {
  const ConfirmProposalResponseModel({
    required this.runId,
    required this.proposalId,
    required this.order,
    this.alreadyConfirmed = false,
    this.directionsAction,
    this.message,
  });

  final String runId;
  final String proposalId;
  final bool alreadyConfirmed;
  final OrderModel order;
  final DirectionsActionModel? directionsAction;
  final String? message;

  factory ConfirmProposalResponseModel.fromJson(Map<String, dynamic> json) {
    final orderMap = JsonHelpers.asMap(json['order'], field: 'order');
    final order = OrderModel.fromJson(orderMap);

    final rawDirections = json['directionsAction'] ?? json['deviceAction'];
    final directionsMap = JsonHelpers.asNullableMap(rawDirections);
    DirectionsActionModel? directionsAction;
    if (directionsMap != null) {
      final normalizedDirections = Map<String, dynamic>.from(directionsMap);
      if (!normalizedDirections.containsKey('allowed')) {
        normalizedDirections['allowed'] =
            json.containsKey('autoLaunchDirections')
            ? JsonHelpers.requireBool(
                json,
                'autoLaunchDirections',
                fallback: false,
              )
            : true;
      }
      directionsAction = DirectionsActionModel.fromJson(normalizedDirections);
    }

    final alreadyConfirmed = json.containsKey('alreadyConfirmed')
        ? JsonHelpers.requireBool(json, 'alreadyConfirmed', fallback: false)
        : JsonHelpers.requireBool(json, 'idempotentReplay', fallback: false);

    return ConfirmProposalResponseModel(
      runId: JsonHelpers.requireString(
        json,
        'runId',
        fallback: order.runId ?? '',
      ),
      proposalId: JsonHelpers.requireString(
        json,
        'proposalId',
        fallback: order.proposalId,
      ),
      alreadyConfirmed: alreadyConfirmed,
      order: order,
      directionsAction: directionsAction,
      message: JsonHelpers.optionalString(json, 'message'),
    );
  }
}

/// Response payload from `POST /api/proposals/:id/cancel`.
class CancelProposalResponseModel {
  const CancelProposalResponseModel({
    required this.proposalId,
    required this.status,
    this.runId,
    this.message,
  });

  final String proposalId;
  final String status;
  final String? runId;
  final String? message;

  factory CancelProposalResponseModel.fromJson(Map<String, dynamic> json) {
    return CancelProposalResponseModel(
      proposalId: JsonHelpers.requireString(
        json,
        'proposalId',
        fallback: JsonHelpers.optionalString(json, 'id') ?? '',
      ),
      status: JsonHelpers.requireString(json, 'status', fallback: 'cancelled'),
      runId: JsonHelpers.optionalString(json, 'runId'),
      message: JsonHelpers.optionalString(json, 'message'),
    );
  }
}
