import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/utils/language_helper.dart';
import '../../../data/models/device_action_model.dart';
import '../../../data/models/json_helpers.dart';
import '../../../data/models/order_model.dart';
import '../../../data/models/proposal_model.dart';
import '../../../data/repositories/assistant_repository.dart';
import '../../../data/repositories/order_repository.dart';
import '../../assistant/controllers/assistant_controller.dart';

/// ViewModel/Controller for reviewing, confirming, or cancelling a proposal.
/// Enforces explicit user approval, stale proposal handling, idempotent retry
/// on lost confirmation responses, and post-save Maps handoff.
class OrderReviewController extends GetxController {
  OrderReviewController({
    required this._orderRepository,
    required this._assistantRepository,
    required this._mapsService,
  });

  final OrderRepository _orderRepository;
  final AssistantRepository _assistantRepository;
  final MapsService _mapsService;

  final Rxn<ProposalModel> proposal = Rxn<ProposalModel>();
  final Rxn<OrderModel> confirmedOrder = Rxn<OrderModel>();
  final Rxn<MapsLaunchResult> mapsResult = Rxn<MapsLaunchResult>();

  final RxBool isLoading = false.obs;
  final RxBool isConfirming = false.obs;
  final RxBool isCancelling = false.obs;
  final RxBool isLaunchingMaps = false.obs;

  final RxnString errorMessage = RxnString();
  final RxBool canRetryConfirm = false.obs;
  final RxnString staleNotice = RxnString();
  final RxBool isStaleNoReplacement = false.obs;
  final RxBool isReplacementProposal = false.obs;

  bool get isBusy =>
      isConfirming.value || isCancelling.value || isLoading.value;

  AppLanguage get _lang => Get.isRegistered<AssistantController>()
      ? Get.find<AssistantController>().lastUserLanguage
      : AppLanguage.en;

  @override
  void onInit() {
    super.onInit();
    _loadInitialProposal();
  }

  Future<void> _loadInitialProposal() async {
    final args = Get.arguments;
    ProposalModel? initialProposal;
    String? proposalId;

    if (args is Map) {
      if (args['proposal'] is ProposalModel) {
        initialProposal = args['proposal'] as ProposalModel;
      }
      if (args['proposalId'] is String) {
        proposalId = args['proposalId'] as String;
      }
    }

    proposalId ??=
        initialProposal?.id ?? _orderRepository.getActiveProposalId();

    if (initialProposal != null) {
      proposal.value = initialProposal;
    }

    if (proposalId == null || proposalId.isEmpty) {
      errorMessage.value = 'No active proposal is available for review.';
      return;
    }

    // Refresh from backend so we always show live proposal status.
    isLoading.value = initialProposal == null;
    try {
      final fresh = await _orderRepository.fetchProposal(proposalId);
      proposal.value = fresh;
      if (fresh.isConfirmed) {
        await _orderRepository.setActiveProposalId(null);
        final orders = await _orderRepository.fetchOrders();
        final matching = orders
            .where((o) => o.proposalId == fresh.id)
            .firstOrNull;
        if (matching != null) {
          confirmedOrder.value = matching;
          _notifyAssistantResolved(
            confirmedOrder: matching,
            runId: matching.runId ?? fresh.runId,
          );
        }
      } else if (fresh.isCancelled) {
        await _orderRepository.setActiveProposalId(null);
        _notifyAssistantResolved(cancelled: true, runId: fresh.runId);
        errorMessage.value =
            'This proposal has already been cancelled. Zero orders were saved.';
      } else if (fresh.isStale) {
        await _orderRepository.setActiveProposalId(null);
        isStaleNoReplacement.value = true;
        staleNotice.value =
            fresh.staleReason ?? 'This proposal is no longer available.';
        _notifyAssistantResolved(runId: fresh.runId);
      }
    } on AppException catch (e) {
      if (e.statusCode == 404 ||
          e.statusCode == 403 ||
          e.code == 'PROPOSAL_NOT_FOUND' ||
          e.code == 'SESSION_MISMATCH') {
        await _orderRepository.setActiveProposalId(null);
        _notifyAssistantResolved();
      }
      if (proposal.value == null) {
        errorMessage.value = e.message;
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Explicitly confirms the exact displayed proposal via backend.
  /// Never creates a local confirmed order before server response.
  Future<void> confirmProposal() async {
    final current = proposal.value;
    if (current == null || !current.isPending || isBusy) return;

    isConfirming.value = true;
    errorMessage.value = null;
    canRetryConfirm.value = false;

    try {
      final response = await _orderRepository.confirmProposal(current.id);
      final savedOrder = response.order;
      confirmedOrder.value = savedOrder;
      staleNotice.value = null;
      isStaleNoReplacement.value = false;
      isReplacementProposal.value = false;

      _notifyAssistantResolved(
        confirmedOrder: savedOrder,
        runId: response.runId,
      );

      // Only trigger Maps handoff AFTER sandbox order is saved.
      final shouldOpenMaps =
          (response.directionsAction?.allowed ?? false) ||
          current.directionsRequested;
      if (shouldOpenMaps) {
        await openDirectionsForSavedOrder(
          order: savedOrder,
          runId: response.runId.isNotEmpty ? response.runId : savedOrder.runId,
        );
      }
    } on AppException catch (e) {
      if (e.isStaleProposal) {
        staleNotice.value = e.message;
        isReplacementProposal.value = false;

        if (e.replacementProposal != null && e.replacementProposal!.isPending) {
          proposal.value = e.replacementProposal;
          isReplacementProposal.value = true;
          isStaleNoReplacement.value = false;

          _notifyAssistantResolved(
            replacementProposal: e.replacementProposal,
            runId: e.replacementProposal!.runId,
          );
        } else {
          proposal.value = current.copyWith(
            status: 'stale',
            staleReason: e.message,
          );
          isStaleNoReplacement.value = true;
          _notifyAssistantResolved(runId: current.runId);
        }
      } else if (e.code == 'PROPOSAL_ALREADY_CONFIRMED') {
        final existingMap = JsonHelpers.asNullableMap(
          e.details?['existingOrder'],
        );
        if (existingMap != null) {
          final existingOrder = OrderModel.fromJson(existingMap);
          confirmedOrder.value = existingOrder;
          _notifyAssistantResolved(
            confirmedOrder: existingOrder,
            runId: existingOrder.runId ?? current.runId,
          );
        } else {
          errorMessage.value = e.message;
          _notifyAssistantResolved(runId: current.runId);
        }
      } else {
        if (e.code == 'PROPOSAL_NOT_PENDING' ||
            e.code == 'PROPOSAL_CANCELLED' ||
            e.code == 'PROPOSAL_NOT_FOUND' ||
            e.code == 'SESSION_MISMATCH') {
          proposal.value = current.copyWith(status: 'cancelled');
          _notifyAssistantResolved(runId: current.runId);
        }
        errorMessage.value = LanguageHelper.friendlyErrorMessage(
          _lang,
          code: e.code,
          fallback: e.message,
        );
        canRetryConfirm.value = e.retryable || e.isNetworkError;
      }
    } catch (_) {
      errorMessage.value = LanguageHelper.confirmVerifyRetryMessage(_lang);
      canRetryConfirm.value = true;
    } finally {
      isConfirming.value = false;
    }
  }

  /// Cancels the pending proposal through the backend.
  Future<void> cancelProposal() async {
    final current = proposal.value;
    if (current == null || isBusy) return;

    isCancelling.value = true;
    errorMessage.value = null;
    canRetryConfirm.value = false;

    try {
      final result = await _orderRepository.cancelProposal(current.id);
      _notifyAssistantResolved(
        cancelled: true,
        runId: result.runId ?? current.runId,
      );
      Get.back();
      Get.snackbar(
        'Proposal Cancelled',
        'No order was created.',
        snackPosition: SnackPosition.TOP,
      );
    } on AppException catch (e) {
      if (e.code == 'PROPOSAL_NOT_PENDING' ||
          e.code == 'PROPOSAL_ALREADY_CONFIRMED' ||
          e.code == 'PROPOSAL_NOT_FOUND' ||
          e.code == 'SESSION_MISMATCH') {
        await _orderRepository.setActiveProposalId(null);
        proposal.value = current.copyWith(status: 'cancelled');
        _notifyAssistantResolved(runId: current.runId);
      }
      errorMessage.value = LanguageHelper.friendlyErrorMessage(
        _lang,
        code: e.code,
        fallback: e.message,
      );
    } catch (_) {
      errorMessage.value = LanguageHelper.cancelErrorMessage(_lang);
    } finally {
      isCancelling.value = false;
    }
  }

  /// Launches Maps handoff for the saved sandbox order and reports outcome
  /// to the backend run trace. Failures never affect order confirmation state.
  Future<void> openDirectionsForSavedOrder({
    OrderModel? order,
    String? runId,
  }) async {
    final targetOrder = order ?? confirmedOrder.value;
    if (targetOrder == null || isLaunchingMaps.value) return;

    isLaunchingMaps.value = true;
    try {
      final result = await _mapsService.openDirections(
        latitude: targetOrder.latitude,
        longitude: targetOrder.longitude,
        restaurantName: targetOrder.restaurantName,
      );
      mapsResult.value = result;

      final targetRunId = runId ?? targetOrder.runId;
      if (targetRunId != null && targetRunId.isNotEmpty) {
        try {
          await _assistantRepository.reportDirectionsOutcome(
            runId: targetRunId,
            result: result,
            orderId: targetOrder.id,
            restaurantId: targetOrder.restaurantId,
          );
        } catch (_) {
          // Device action reporting error must not fail order state.
        }
      }
    } finally {
      isLaunchingMaps.value = false;
    }
  }

  void openHistory() {
    Get.toNamed(AppRoutes.orderHistory);
  }

  void openRunActivity() {
    final runId = confirmedOrder.value?.runId ?? proposal.value?.runId;
    Get.toNamed(AppRoutes.agentActivity, arguments: {'runId': runId});
  }

  /// Syncs proposal resolution back to [AssistantController] if it is active.
  void _notifyAssistantResolved({
    OrderModel? confirmedOrder,
    ProposalModel? replacementProposal,
    bool cancelled = false,
    String? runId,
  }) {
    if (Get.isRegistered<AssistantController>()) {
      Get.find<AssistantController>().handleProposalResolved(
        confirmedOrder: confirmedOrder,
        replacementProposal: replacementProposal,
        cancelled: cancelled,
        runId: runId,
      );
    }
  }
}
