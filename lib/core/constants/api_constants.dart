/// Backend REST endpoint paths shared between MockApiService and RealApiService.
class ApiConstants {
  ApiConstants._();

  static const String health = '/api/health';
  static const String agentChat = '/api/agent/chat';
  static const String orders = '/api/orders';
  static const String lastOrder = '/api/orders/last';

  static String proposalById(String proposalId) => '/api/proposals/$proposalId';
  static String confirmProposal(String proposalId) =>
      '/api/proposals/$proposalId/confirm';
  static String cancelProposal(String proposalId) =>
      '/api/proposals/$proposalId/cancel';
  static String runById(String runId) => '/api/runs/$runId';
  static String runDeviceActions(String runId) =>
      '/api/runs/$runId/device-actions';
}
