import '../models/agent_run_model.dart';
import '../models/chat_request_model.dart';
import '../models/chat_response_model.dart';
import '../models/confirm_proposal_request_model.dart';
import '../models/confirm_proposal_response_model.dart';
import '../models/device_action_model.dart';
import '../models/health_response_model.dart';
import '../models/order_model.dart';
import '../models/proposal_model.dart';

/// Shared contract implemented by both [MockApiService] and [RealApiService].
/// Controllers and repositories depend exclusively on this interface.
abstract class ApiService {
  Future<HealthResponseModel> checkHealth();

  Future<ChatResponseModel> sendChat(ChatRequestModel request);

  Future<ProposalModel> getProposal(
    String proposalId, {
    required String sessionId,
  });

  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId, {
    required ConfirmProposalRequestModel request,
  });

  Future<CancelProposalResponseModel> cancelProposal(
    String proposalId, {
    required String sessionId,
  });

  Future<List<OrderModel>> getOrders({required String sessionId});

  Future<OrderModel?> getLastOrder({required String sessionId});

  Future<AgentRunModel> getRun(String runId, {required String sessionId});

  Future<void> reportDeviceAction(
    String runId, {
    required DeviceActionReportRequest request,
  });
}
