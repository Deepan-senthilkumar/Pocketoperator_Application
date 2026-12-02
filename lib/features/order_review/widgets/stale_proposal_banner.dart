import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

/// Prominent notice displayed when the backend rejects a stale proposal
/// (HTTP 409 STALE_PROPOSAL) due to changed price or availability.
class StaleProposalBanner extends StatelessWidget {
  const StaleProposalBanner({
    super.key,
    required this.message,
    required this.hasReplacement,
  });

  final String message;
  final bool hasReplacement;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warningSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppTheme.warning,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasReplacement
                      ? 'Price or Availability Changed — Fresh Approval Required'
                      : 'Proposal No Longer Available',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.warning,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 13,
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
