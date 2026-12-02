import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/chat_message_model.dart';
import '../../../data/models/device_action_model.dart';
import '../../../data/models/proposal_model.dart';
import 'proposal_preview_card.dart';

/// Conversational message bubble supporting proposals, directions outcomes,
/// trace shortcuts, and retry actions on network/backend errors.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.onReviewProposal,
    required this.onRetryMessage,
    required this.onOpenDirections,
    required this.onViewActivity,
    this.onCancelProposal,
    this.activeProposalId,
    this.lastMapsResult,
  });

  final ChatMessageModel message;
  final void Function(ProposalModel proposal) onReviewProposal;
  final void Function(ProposalModel proposal)? onCancelProposal;
  final void Function(String text, String requestId) onRetryMessage;
  final void Function(DirectionsActionModel action, String? runId)
  onOpenDirections;
  final void Function(String runId) onViewActivity;
  final String? activeProposalId;
  final MapsLaunchResult? lastMapsResult;

  @override
  Widget build(BuildContext context) {
    final timeLabel = DateFormat('h:mm a').format(message.timestamp.toLocal());
    if (message.isUser) {
      return _buildUserCommandPill(context, timeLabel);
    }
    return _buildOperatorFeedCard(context, timeLabel);
  }

  Widget _buildUserCommandPill(BuildContext context, String timeLabel) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.80,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD1FAE5), Color(0xFFA7F3D0)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(14),
              topRight: Radius.circular(14),
              bottomLeft: Radius.circular(14),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.text,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                timeLabel,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOperatorFeedCard(BuildContext context, String timeLabel) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: message.isError ? AppTheme.error : AppTheme.navyPrimary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Icon(
              message.isError
                  ? Icons.error_outline_rounded
                  : Icons.smart_toy_rounded,
              size: 15,
              color: message.isError ? Colors.white : const Color(0xFF2DD4BF),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.82,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: message.isError
                      ? AppTheme.errorSurface
                      : AppTheme.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(14),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message.text,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    if (message.proposal != null &&
                        message.proposal!.isPending) ...[
                      const SizedBox(height: 10),
                      ProposalPreviewCard(
                        proposal: message.proposal!,
                        onReviewTap: () => onReviewProposal(message.proposal!),
                        onCancelTap: onCancelProposal == null
                            ? null
                            : () => onCancelProposal!(message.proposal!),
                      ),
                    ],
                    if (message.directionsAction != null &&
                        message.directionsAction!.allowed) ...[
                      const SizedBox(height: 8),
                      _DirectionsActionCard(
                        action: message.directionsAction!,
                        lastMapsResult: lastMapsResult,
                        onTap: () => onOpenDirections(
                          message.directionsAction!,
                          message.runId,
                        ),
                      ),
                    ],
                    if (message.canRetry) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => onRetryMessage(
                          message.retryMessageText!,
                          message.retryRequestId!,
                        ),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Retry request'),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      timeLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectionsActionCard extends StatelessWidget {
  const _DirectionsActionCard({
    required this.action,
    required this.onTap,
    this.lastMapsResult,
  });

  final DirectionsActionModel action;
  final MapsLaunchResult? lastMapsResult;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final matchesLast =
        lastMapsResult != null &&
        lastMapsResult!.latitude == action.latitude &&
        lastMapsResult!.longitude == action.longitude;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            action.restaurantName ?? 'Restaurant Destination',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          if (action.hasValidCoordinates) ...[
            const SizedBox(height: 2),
            Text(
              'Demo coordinates: ${action.latitude}, ${action.longitude}',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          if (matchesLast) ...[
            const SizedBox(height: 6),
            Text(
              '${lastMapsResult!.outcome.label}: ${lastMapsResult!.message}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: lastMapsResult!.succeeded
                    ? AppTheme.success
                    : AppTheme.error,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onTap,
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Open Directions'),
            ),
          ),
        ],
      ),
    );
  }
}
