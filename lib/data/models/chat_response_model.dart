import 'device_action_model.dart';
import 'json_helpers.dart';
import 'order_model.dart';
import 'proposal_model.dart';

/// Supported response discriminators returned by `/api/agent/chat`.
enum ChatResponseType {
  clarification('clarification'),
  proposal('proposal'),
  noMatch('no_match'),
  directions('directions'),
  unsupported('unsupported'),
  message('message');

  const ChatResponseType(this.value);
  final String value;

  static ChatResponseType fromRaw(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'clarification':
        return ChatResponseType.clarification;
      case 'proposal':
        return ChatResponseType.proposal;
      case 'no_match':
        return ChatResponseType.noMatch;
      case 'directions':
        return ChatResponseType.directions;
      case 'unsupported':
        return ChatResponseType.unsupported;
      case 'message':
      default:
        return ChatResponseType.message;
    }
  }
}

/// Response payload from `POST /api/agent/chat`.
class ChatResponseModel {
  const ChatResponseModel({
    required this.sessionId,
    required this.runId,
    required this.type,
    required this.message,
    this.proposal,
    this.order,
    this.directionsAction,
  });

  final String sessionId;
  final String runId;
  final ChatResponseType type;
  final String message;
  final ProposalModel? proposal;
  final OrderModel? order;
  final DirectionsActionModel? directionsAction;

  factory ChatResponseModel.fromJson(Map<String, dynamic> json) {
    final proposalMap = JsonHelpers.asNullableMap(json['proposal']);
    final orderMap = JsonHelpers.asNullableMap(json['order']);
    final directionsMap = JsonHelpers.asNullableMap(
      json['directionsAction'] ?? json['deviceAction'],
    );
    final rawType = JsonHelpers.requireString(
      json,
      'type',
      fallback: 'message',
    );

    return ChatResponseModel(
      sessionId: JsonHelpers.requireString(json, 'sessionId', fallback: ''),
      runId: JsonHelpers.requireString(json, 'runId'),
      type: ChatResponseType.fromRaw(rawType),
      message: JsonHelpers.requireString(json, 'message'),
      proposal: proposalMap != null
          ? ProposalModel.fromJson(proposalMap)
          : null,
      order: orderMap != null ? OrderModel.fromJson(orderMap) : null,
      directionsAction: directionsMap != null
          ? DirectionsActionModel.fromJson(directionsMap)
          : null,
    );
  }
}
