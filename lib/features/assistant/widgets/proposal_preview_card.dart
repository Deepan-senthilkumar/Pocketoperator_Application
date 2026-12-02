import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/proposal_model.dart';

/// Meal proposal card matching the clean card + dietary pill + teal price layout.
class ProposalPreviewCard extends StatelessWidget {
  const ProposalPreviewCard({
    super.key,
    required this.proposal,
    required this.onReviewTap,
    this.onCancelTap,
    this.isBanner = false,
  });

  final ProposalModel proposal;
  final VoidCallback onReviewTap;
  final VoidCallback? onCancelTap;
  final bool isBanner;

  @override
  Widget build(BuildContext context) {
    final isVeg = proposal.vegetarian;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isBanner ? 12 : 12),
      decoration: BoxDecoration(
        color: isBanner ? AppTheme.navySurface : AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isBanner
              ? AppTheme.navyPrimary.withValues(alpha: 0.22)
              : const Color(0xFFEAF0F6),
        ),
        boxShadow: isBanner
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: isVeg
                      ? AppTheme.successSurface
                      : AppTheme.warningSurface,
                  borderRadius: BorderRadius.circular(12),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      proposal.restaurantName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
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
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.tealAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                proposal.formattedTotal,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.tealAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (onCancelTap != null)
            Row(
              children: [
                OutlinedButton(
                  onPressed: onCancelTap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.error,
                    side: BorderSide(
                      color: AppTheme.error.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onReviewTap,
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: Text(
                      isBanner ? 'Resume Order Review' : 'Review & Confirm',
                    ),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onReviewTap,
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: Text(
                  isBanner ? 'Resume Order Review' : 'Review & Confirm',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
