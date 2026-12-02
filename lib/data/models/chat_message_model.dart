import 'chat_response_model.dart';
import 'device_action_model.dart';
import 'json_helpers.dart';
import 'order_model.dart';
import 'proposal_model.dart';

enum ChatMessageSender { user, assistant }

/// View-layer message item displayed in the conversational Assistant timeline.
class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.responseType,
    this.runId,
    this.proposal,
    this.order,
    this.directionsAction,
    this.isError = false,
    this.retryRequestId,
    this.retryMessageText,
  });

  final String id;
  final ChatMessageSender sender;
  final String text;
  final DateTime timestamp;
  final ChatResponseType? responseType;
  final String? runId;
  final ProposalModel? proposal;
  final OrderModel? order;
  final DirectionsActionModel? directionsAction;
  final bool isError;
  final String? retryRequestId;
  final String? retryMessageText;

  bool get isUser => sender == ChatMessageSender.user;
  bool get isAssistant => sender == ChatMessageSender.assistant;
  bool get canRetry => isError && retryMessageText != null;

  ChatMessageModel copyWith({
    ProposalModel? proposal,
    bool clearProposal = false,
  }) {
    return ChatMessageModel(
      id: id,
      sender: sender,
      text: text,
      timestamp: timestamp,
      responseType: responseType,
      runId: runId,
      proposal: clearProposal ? null : (proposal ?? this.proposal),
      order: order,
      directionsAction: directionsAction,
      isError: isError,
      retryRequestId: retryRequestId,
      retryMessageText: retryMessageText,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sender': sender.name,
      'text': text,
      'timestamp': timestamp.toUtc().toIso8601String(),
      if (responseType != null) 'responseType': responseType!.value,
      if (runId != null) 'runId': runId,
      if (proposal != null) 'proposal': proposal!.toJson(),
      if (order != null) 'order': order!.toJson(),
      if (directionsAction != null)
        'directionsAction': directionsAction!.toJson(),
    };
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final senderRaw = JsonHelpers.optionalString(json, 'sender') ?? 'assistant';
    final sender = senderRaw == ChatMessageSender.user.name
        ? ChatMessageSender.user
        : ChatMessageSender.assistant;

    final responseRaw = JsonHelpers.optionalString(json, 'responseType');
    final proposalMap = JsonHelpers.asNullableMap(json['proposal']);
    final orderMap = JsonHelpers.asNullableMap(json['order']);
    final directionsMap = JsonHelpers.asNullableMap(json['directionsAction']);

    ProposalModel? parsedProposal;
    if (proposalMap != null) {
      try {
        parsedProposal = ProposalModel.fromJson(proposalMap);
      } catch (_) {}
    }

    OrderModel? parsedOrder;
    if (orderMap != null) {
      try {
        parsedOrder = OrderModel.fromJson(orderMap);
      } catch (_) {}
    }

    DirectionsActionModel? parsedDirections;
    if (directionsMap != null) {
      try {
        parsedDirections = DirectionsActionModel.fromJson(directionsMap);
      } catch (_) {}
    }

    final tsRaw = JsonHelpers.optionalString(json, 'timestamp');
    final parsedTs = tsRaw != null ? DateTime.tryParse(tsRaw) : null;

    return ChatMessageModel(
      id: JsonHelpers.requireString(json, 'id'),
      sender: sender,
      text: JsonHelpers.optionalString(json, 'text') ?? '',
      timestamp: parsedTs ?? DateTime.now(),
      responseType: responseRaw != null
          ? ChatResponseType.fromRaw(responseRaw)
          : null,
      runId: JsonHelpers.optionalString(json, 'runId'),
      proposal: parsedProposal,
      order: parsedOrder,
      directionsAction: parsedDirections,
    );
  }
}
