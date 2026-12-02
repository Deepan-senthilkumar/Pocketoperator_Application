import '../../core/errors/app_exception.dart';
import '../../core/services/storage_service.dart';
import '../../data/models/agent_run_model.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/models/chat_request_model.dart';
import '../../data/models/chat_response_model.dart';
import '../../data/models/confirm_proposal_response_model.dart';
import '../../data/models/device_action_model.dart';
import '../../data/models/proposal_model.dart';
import '../../data/services/api_service.dart';

/// Repository handling assistant chat, session scoping, active proposal
/// recovery, and observable agent run reporting.
class AssistantRepository {
  AssistantRepository({
    required ApiService apiService,
    required StorageService storageService,
  }) : _api = apiService,
       _storage = storageService;

  final ApiService _api;
  final StorageService _storage;

  String get sessionId => _storage.getOrCreateSessionId();
  String? get activeProposalId => _storage.getActiveProposalId();
  String? get activeRunId => _storage.getActiveRunId();
  List<String> get recentRunIds => _storage.getRecentRunIds();

  List<ChatMessageModel> loadChatHistory() => _storage.getChatHistory();

  Future<void> saveChatHistory(List<ChatMessageModel> messages) =>
      _storage.saveChatHistory(messages);

  Future<ChatResponseModel> sendChat({
    required String message,
    required String requestId,
  }) async {
    final response = await _api.sendChat(
      ChatRequestModel(
        sessionId: sessionId,
        message: message,
        requestId: requestId,
      ),
    );
    await _storage.setActiveRunId(response.runId);
    if (response.proposal != null && response.proposal!.isPending) {
      await _storage.setActiveProposalId(response.proposal!.id);
    }
    return response;
  }

  /// Restores a previously prepared proposal from the backend on app startup/resume.
  Future<ProposalModel?> restorePendingProposal() async {
    final proposalId = _storage.getActiveProposalId();
    if (proposalId == null || proposalId.isEmpty) return null;

    try {
      final proposal = await _api.getProposal(proposalId, sessionId: sessionId);
      if (proposal.isPending) {
        return proposal;
      }
      // Terminal state (cancelled, confirmed, expired): clear stale pointer.
      await _storage.setActiveProposalId(null);
      return proposal;
    } on AppException catch (e) {
      if (e.statusCode == 404 ||
          e.statusCode == 403 ||
          e.code == 'PROPOSAL_NOT_FOUND' ||
          e.code == 'SESSION_MISMATCH') {
        await _storage.setActiveProposalId(null);
        return null;
      }
      rethrow;
    }
  }

  Future<AgentRunModel> fetchRun(String runId) {
    return _api.getRun(runId, sessionId: sessionId);
  }

  /// Reports observed Maps handoff outcome to the backend run log.
  /// Failures are non-fatal and must never trigger duplicate orders.
  Future<void> reportDirectionsOutcome({
    required String runId,
    required MapsLaunchResult result,
    String? orderId,
    String? restaurantId,
  }) async {
    await _api.reportDeviceAction(
      runId,
      request: DeviceActionReportRequest(
        sessionId: sessionId,
        action: 'open_directions',
        outcome: result.outcome.apiValue,
        orderId: orderId,
        restaurantId: restaurantId,
        latitude: result.latitude,
        longitude: result.longitude,
        message: result.message,
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  Future<CancelProposalResponseModel> cancelProposal(String proposalId) async {
    final result = await _api.cancelProposal(proposalId, sessionId: sessionId);
    if (_storage.getActiveProposalId() == proposalId) {
      await _storage.setActiveProposalId(null);
    }
    return result;
  }
}
