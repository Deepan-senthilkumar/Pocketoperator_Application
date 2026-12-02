import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/mock_mode_banner.dart';
import '../../../core/widgets/state_views.dart';
import '../../assistant/widgets/pocket_operator_header.dart';
import '../controllers/order_review_controller.dart';
import '../widgets/order_proposal_card.dart';
import '../widgets/order_success_card.dart';
import '../widgets/stale_proposal_banner.dart';

/// Order review & confirmation screen requiring explicit user approval.
class OrderReviewView extends GetView<OrderReviewController> {
  const OrderReviewView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PocketOperatorHeader.chatBackground,
      body: Column(
        children: [
          PocketOperatorHeader(
            title: 'Order Details',
            subtitle: 'AI-Powered Meal Assistant',
            showBackButton: true,
            onBackTap: () => Get.back(),
            onHistoryTap: controller.openHistory,
          ),
          const MockModeBanner(),
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                color: PocketOperatorHeader.chatBackground,
                image: DecorationImage(
                  image: AssetImage('assets/chat_bg.jpg'),
                  fit: BoxFit.cover,
                  opacity: 0.45,
                ),
              ),
              child: Obx(() {
                if (controller.isLoading.value &&
                    controller.proposal.value == null) {
                  return const LoadingStateView(
                    message: 'Fetching latest proposal state...',
                  );
                }

                final order = controller.confirmedOrder.value;
                if (order != null) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: OrderSuccessCard(
                      order: order,
                      mapsResult: controller.mapsResult.value,
                      isLaunchingMaps: controller.isLaunchingMaps.value,
                      onOpenDirections: controller.openDirectionsForSavedOrder,
                      onViewHistory: controller.openHistory,
                      onViewActivity: controller.openRunActivity,
                    ),
                  );
                }

                final proposal = controller.proposal.value;
                if (proposal == null) {
                  return EmptyStateView(
                    icon: Icons.receipt_outlined,
                    title: 'No Proposal Found',
                    subtitle:
                        controller.errorMessage.value ??
                        'Ask Pocket Operator to find a meal first.',
                    actionLabel: 'Back to Assistant',
                    onAction: () => Get.back(),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (controller.staleNotice.value != null) ...[
                        StaleProposalBanner(
                          message: controller.staleNotice.value!,
                          hasReplacement:
                              !controller.isStaleNoReplacement.value,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (!controller.isStaleNoReplacement.value)
                        OrderProposalCard(
                          proposal: proposal,
                          isReplacement: controller.isReplacementProposal.value,
                        ),
                      if (controller.errorMessage.value != null) ...[
                        const SizedBox(height: 14),
                        _ErrorAlertBox(message: controller.errorMessage.value!),
                      ],
                      const SizedBox(height: 18),
                      if (proposal.isPending &&
                          !controller.isStaleNoReplacement.value) ...[
                        ElevatedButton(
                          key: const Key('confirm_proposal_button'),
                          onPressed: controller.isBusy
                              ? null
                              : controller.confirmProposal,
                          child: controller.isConfirming.value
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: AppTheme.onPrimaryDark,
                                  ),
                                )
                              : Text(
                                  controller.canRetryConfirm.value
                                      ? 'Retry Confirmation'
                                      : controller.isReplacementProposal.value
                                      ? 'Confirm Updated Proposal'
                                      : 'Confirm Order',
                                ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const Key('cancel_proposal_button'),
                          onPressed: controller.isBusy
                              ? null
                              : controller.cancelProposal,
                          child: controller.isCancelling.value
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.navyPrimary,
                                  ),
                                )
                              : const Text('Cancel Proposal'),
                        ),
                      ] else ...[
                        ElevatedButton(
                          onPressed: () => Get.back(),
                          child: const Text('Back to Assistant'),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorAlertBox extends StatelessWidget {
  const _ErrorAlertBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.errorSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppTheme.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textPrimary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
