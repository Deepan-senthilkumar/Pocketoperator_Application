/// Request payload for `POST /api/proposals/:id/confirm`.
class ConfirmProposalRequestModel {
  const ConfirmProposalRequestModel({
    required this.sessionId,
    required this.idempotencyKey,
  });

  final String sessionId;
  final String idempotencyKey;

  Map<String, dynamic> toJson() {
    return {'sessionId': sessionId, 'idempotencyKey': idempotencyKey};
  }
}
