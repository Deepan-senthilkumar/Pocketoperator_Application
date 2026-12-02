import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/proposal_model.dart';

/// Displays the exact backend-prepared proposal fields before explicit confirmation.
class OrderProposalCard extends StatelessWidget {
  const OrderProposalCard({
    super.key,
    required this.proposal,
    required this.isReplacement,
  });

  final ProposalModel proposal;
  final bool isReplacement;

  @override
  Widget build(BuildContext context) {
    final isVeg = proposal.vegetarian;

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
                      proposal.itemName,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      proposal.restaurantName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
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
                                color: isVeg
                                    ? AppTheme.success
                                    : AppTheme.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                proposal.dietaryLabel,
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.tealSurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Sandbox Pickup',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.tealAccent,
                            ),
                          ),
                        ),
                        if (isReplacement)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.warningSurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Updated',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.warning,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    proposal.formattedTotal,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.tealAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Qty: ${proposal.quantity}',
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
              _InfoRow(
                icon: Icons.tag_rounded,
                label: 'Proposal ID',
                value: proposal.id,
                mono: true,
              ),
              const Divider(height: 16),
              _InfoRow(
                icon: Icons.eco_outlined,
                label: 'Diet Preference',
                value: proposal.dietaryLabel,
              ),
              const Divider(height: 16),
              _InfoRow(
                icon: Icons.payments_outlined,
                label: 'Item Price',
                value: proposal.formattedUnitPrice,
              ),
              const Divider(height: 16),
              const _InfoRow(
                icon: Icons.receipt_outlined,
                label: 'Taxes & Fees',
                value: '₹0 (inclusive)',
              ),
              const Divider(height: 16),
              _InfoRow(
                icon: Icons.shopping_bag_outlined,
                label: 'Total (Sandbox)',
                value: proposal.formattedTotal,
                boldValue: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.mono = false,
    this.boldValue = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool mono;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppTheme.tealAccent),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: mono ? 11.5 : 13.5,
              fontFamily: mono ? 'monospace' : null,
              fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
              color: boldValue ? AppTheme.tealAccent : AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
