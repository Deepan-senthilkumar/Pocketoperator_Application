import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/mock_mode_banner.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/device_action_model.dart';
import '../../assistant/widgets/pocket_operator_header.dart';
import '../controllers/order_history_controller.dart';
import '../widgets/order_history_card.dart';

/// Displays confirmed sandbox orders fetched from the backend database.
class OrderHistoryView extends GetView<OrderHistoryController> {
  const OrderHistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PocketOperatorHeader.chatBackground,
      body: Column(
        children: [
          PocketOperatorHeader(
            title: 'Order History',
            subtitle: 'Your confirmed meal orders',
            showBackButton: true,
            onBackTap: () => Get.back(),
            onRefreshTap: controller.fetchOrders,
          ),
          const MockModeBanner(),
          Obx(() {
            final mapsResult = controller.lastMapsResult.value;
            if (mapsResult == null) return const SizedBox.shrink();
            return _MapsOutcomeBanner(
              result: mapsResult,
              onDismiss: controller.dismissMapsBanner,
            );
          }),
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
              if (controller.isLoading.value && controller.orders.isEmpty) {
                return const LoadingStateView(
                  message: 'Loading your orders...',
                );
              }

              if (controller.errorMessage.value != null &&
                  controller.orders.isEmpty) {
                return ErrorStateView(
                  title: 'Could Not Load History',
                  message: controller.errorMessage.value!,
                  onRetry: controller.fetchOrders,
                );
              }

              if (controller.orders.isEmpty) {
                return EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'No Orders Yet',
                  subtitle: 'Your confirmed meal pickup orders will appear here.',
                  actionLabel: 'Back to Assistant',
                  onAction: () => Get.back(),
                );
              }

              return RefreshIndicator(
                color: AppTheme.tealAccent,
                onRefresh: controller.fetchOrders,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                  itemCount: controller.orders.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return _MyOrdersBanner(count: controller.orders.length);
                    }
                    final order = controller.orders[index - 1];
                    return Obx(
                      () => OrderHistoryCard(
                        order: order,
                        isLaunchingDirections:
                            controller.launchingOrderId.value == order.id,
                        onOpenDirections: () => controller.openDirections(order),
                        onViewTrace:
                            order.runId != null && order.runId!.isNotEmpty
                            ? () => controller.openRunTrace(order.runId!)
                            : null,
                      ),
                    );
                  },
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

class _MyOrdersBanner extends StatelessWidget {
  const _MyOrdersBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 108,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCDE9E7)),
        image: const DecorationImage(
          image: AssetImage('assets/orders_banner.jpg'),
          fit: BoxFit.cover,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 150, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'My Orders',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: PocketOperatorHeader.navyStart,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Your meal order history\n$count ${count == 1 ? "confirmed order" : "confirmed orders"}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: PocketOperatorHeader.navyStart,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapsOutcomeBanner extends StatelessWidget {
  const _MapsOutcomeBanner({required this.result, required this.onDismiss});

  final MapsLaunchResult result;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isOk = result.succeeded;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOk ? AppTheme.tealSurface : AppTheme.errorSurface,
        border: Border(
          bottom: BorderSide(
            color: (isOk ? AppTheme.tealAccent : AppTheme.error).withValues(
              alpha: 0.3,
            ),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isOk ? Icons.map_outlined : Icons.location_off_outlined,
            size: 18,
            color: isOk ? AppTheme.tealAccent : AppTheme.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.outcome.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isOk ? AppTheme.tealAccent : AppTheme.error,
                  ),
                ),
                Text(
                  result.message,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 16),
          ),
        ],
      ),
    );
  }
}
