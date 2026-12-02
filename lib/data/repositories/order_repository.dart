import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/services/storage_service.dart';
import '../models/confirm_proposal_request_model.dart';
import '../models/confirm_proposal_response_model.dart';
import '../models/order_model.dart';
import '../models/proposal_model.dart';
import '../services/api_service.dart';

/// Repository managing proposal confirmation idempotency, stale proposal
/// replacement, proposal cancellation, and backend-backed order history.
class OrderRepository {
  OrderRepository({
    required ApiService apiService,
    required StorageService storageService,
    Uuid? uuid,
  }) : _api = apiService,
       _storage = storageService,
       _uuid = uuid ?? const Uuid();

  final ApiService _api;
  final StorageService _storage;
  final Uuid _uuid;

  String get sessionId => _storage.getOrCreateSessionId();

  /// Generates or reuses a persisted idempotency key for [proposalId] BEFORE
  /// dispatching the network request, ensuring retries never create duplicates.
  Future<ConfirmProposalResponseModel> confirmProposal(
    String proposalId,
  ) async {
    final pending = _storage.getPendingConfirmation();
    final String idempotencyKey;
    if (pending != null && pending.proposalId == proposalId) {
      idempotencyKey = pending.idempotencyKey;
    } else {
      idempotencyKey = 'idem_${_uuid.v4()}';
      await _storage.savePendingConfirmation(
        proposalId: proposalId,
        idempotencyKey: idempotencyKey,
      );
    }

    try {
      final result = await _api.confirmProposal(
        proposalId,
        request: ConfirmProposalRequestModel(
          sessionId: sessionId,
          idempotencyKey: idempotencyKey,
        ),
      );
      await _storage.clearPendingConfirmation();
      await _storage.setActiveProposalId(null);
      if (result.runId.isNotEmpty) {
        await _storage.setActiveRunId(result.runId);
      }
      return result;
    } on AppException catch (e) {
      if (e.isStaleProposal) {
        await _storage.clearPendingConfirmation();
        if (e.replacementProposal != null && e.replacementProposal!.isPending) {
          await _storage.setActiveProposalId(e.replacementProposal!.id);
        } else {
          await _storage.setActiveProposalId(null);
        }
      } else if (!e.retryable && !e.isNetworkError) {
        // Non-retryable terminal server rejections should clear stale key.
        await _storage.clearPendingConfirmation();
        if (e.code == 'PROPOSAL_ALREADY_CONFIRMED' ||
            e.code == 'PROPOSAL_NOT_PENDING' ||
            e.code == 'PROPOSAL_CANCELLED' ||
            e.code == 'PROPOSAL_NOT_FOUND' ||
            e.code == 'SESSION_MISMATCH') {
          await _storage.setActiveProposalId(null);
        }
      }
      rethrow;
    }
  }

  Future<CancelProposalResponseModel> cancelProposal(String proposalId) async {
    final res = await _api.cancelProposal(proposalId, sessionId: sessionId);
    await _storage.clearPendingConfirmation();
    await _storage.setActiveProposalId(null);
    if (res.runId != null && res.runId!.isNotEmpty) {
      await _storage.setActiveRunId(res.runId);
    }
    return res;
  }

  Future<ProposalModel> fetchProposal(String proposalId) {
    return _api.getProposal(proposalId, sessionId: sessionId);
  }

  Future<void> setActiveProposalId(String? proposalId) {
    return _storage.setActiveProposalId(proposalId);
  }

  String? getActiveProposalId() => _storage.getActiveProposalId();

  Future<List<OrderModel>> fetchOrders() {
    return _api.getOrders(sessionId: sessionId);
  }
}
