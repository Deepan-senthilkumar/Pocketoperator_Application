import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/device_action_model.dart';
import '../../../data/models/order_model.dart';

/// Displays confirmed sandbox order details and clearly separates
/// "Sandbox order saved" from the subsequent Maps handoff outcome.
class OrderSuccessCard extends StatelessWidget {
  const OrderSuccessCard({
    super.key,
    required this.order,
    required this.mapsResult,
    required this.isLaunchingMaps,
    required this.onOpenDirections,
    required this.onViewHistory,
    required this.onViewActivity,
  });

  final OrderModel order;
  final MapsLaunchResult? mapsResult;
  final bool isLaunchingMaps;
  final VoidCallback onOpenDirections;
  final VoidCallback onViewHistory;
  final VoidCallback onViewActivity;

  @override
  Widget build(BuildContext context) {
    final formattedTime = DateFormat('dd MMM yyyy, h:mm a')
        .format(order.createdAt.toLocal());
    final isVeg = order.vegetarian;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEAF0F6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: isVeg
                      ? AppTheme.successSurface
                      : AppTheme.warningSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Icon(
                  isVeg ? Icons.rice_bowl_rounded : Icons.lunch_dining_rounded,
                  color: isVeg ? AppTheme.success : AppTheme.warning,
                  size: 30,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.itemName,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.restaurantName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isVeg
                            ? AppTheme.successSurface
                            : AppTheme.warningSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isVeg
                                ? Icons.eco_rounded
                                : Icons.restaurant_rounded,
                            size: 12,
                            color: isVeg ? AppTheme.success : AppTheme.warning,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            order.dietaryLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isVeg
                                  ? AppTheme.success
                                  : AppTheme.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    order.formattedTotal,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.tealAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Qty: ${order.quantity}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEAF0F6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.tealSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 18,
                      color: AppTheme.tealAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Order Summary',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SummaryRow(label: 'Meal Price', value: order.formattedTotal),
              const Divider(height: 14),
              _SummaryRow(label: 'Quantity', value: '${order.quantity}'),
              const Divider(height: 14),
              _SummaryRow(
                label: 'Total Amount',
                value: order.formattedTotal,
                emphasize: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEAF0F6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.tealSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.assignment_outlined,
                      size: 18,
                      color: AppTheme.tealAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Order Information',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SummaryRow(label: 'Order Date', value: formattedTime),
              const Divider(height: 14),
              _SummaryRow(label: 'Order ID', value: order.id, mono: true),
              const Divider(height: 14),
              _SummaryRow(
                label: 'Diet Preference',
                value: order.dietaryLabel,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEAF0F6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 26,
                color: AppTheme.success,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sandbox Order Saved',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your sandbox food order is saved successfully.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.tealSurface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 13,
                      color: AppTheme.tealAccent,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Sandbox Pickup',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.tealAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (mapsResult != null) ...[
          const SizedBox(height: 12),
          _MapsStatusCard(result: mapsResult!),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          key: const Key('success_open_directions_button'),
          onPressed: isLaunchingMaps ? null : onOpenDirections,
          icon: isLaunchingMaps
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.onPrimaryDark,
                  ),
                )
              : const Icon(Icons.directions_outlined, size: 20),
          label: Text(
            mapsResult == null ? 'Open directions' : 'Open directions again',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('success_view_history_button'),
                onPressed: onViewHistory,
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('View history'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onViewActivity,
                icon: const Icon(Icons.account_tree_outlined, size: 18),
                label: const Text('Agent trace'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MapsStatusCard extends StatelessWidget {
  const _MapsStatusCard({required this.result});

  final MapsLaunchResult result;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (result.outcome) {
      MapsHandoffOutcome.mapsOpened => (
        AppTheme.tealSurface,
        AppTheme.tealAccent,
        Icons.map_outlined,
      ),
      MapsHandoffOutcome.browserFallbackOpened => (
        AppTheme.navySurface,
        AppTheme.navyPrimary,
        Icons.open_in_browser_outlined,
      ),
      MapsHandoffOutcome.couldNotOpen => (
        AppTheme.errorSurface,
        AppTheme.error,
        Icons.location_off_outlined,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.outcome.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  result.message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.mono = false,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool mono;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: emphasize ? 16 : 13.5,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
                color: emphasize ? AppTheme.navyPrimary : AppTheme.textPrimary,
                fontFamily: mono ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
