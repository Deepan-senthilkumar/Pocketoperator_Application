/// Request payload for `POST /api/agent/chat`.
class ChatRequestModel {
  const ChatRequestModel({
    required this.sessionId,
    required this.message,
    required this.requestId,
  });

  final String sessionId;
  final String message;
  final String requestId;

  Map<String, dynamic> toJson() {
    return {'sessionId': sessionId, 'message': message, 'requestId': requestId};
  }
}
