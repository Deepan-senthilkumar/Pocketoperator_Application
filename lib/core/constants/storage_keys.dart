/// Keys used for lightweight local persistence in GetStorage.
class StorageKeys {
  StorageKeys._();

  static const String boxName = 'pocket_operator_storage';
  static const String sessionId = 'session_id';
  static const String activeProposalId = 'active_proposal_id';
  static const String activeRunId = 'active_run_id';
  static const String recentRunIds = 'recent_run_ids';
  static const String pendingConfirmProposalId = 'pending_confirm_proposal_id';
  static const String pendingIdempotencyKey = 'pending_idempotency_key';
  static const String chatHistory = 'chat_history_v1';

  // Dev-only mock persistence keys so MockApiService also survives restarts.
  static const String mockOrders = 'mock_orders_v1';
  static const String mockProposals = 'mock_proposals_v1';
  static const String mockRuns = 'mock_runs_v1';
  static const String mockSessionPrefs = 'mock_session_prefs_v1';
  static const String mockCatalogOverrides = 'mock_catalog_overrides_v1';
}
