import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../data/models/agent_run_model.dart';

/// Displays one observable step in the Agent Activity timeline card.
class AgentStepTile extends StatelessWidget {
  const AgentStepTile({super.key, required this.step, required this.isLast});

  final AgentStepModel step;
  final bool isLast;

  IconData _iconForStep(bool hasError) {
    if (hasError) return Icons.error_outline_rounded;
    final tool = (step.toolName ?? '').toLowerCase();
    final title = step.title.toLowerCase();
    if (tool.isNotEmpty) return Icons.settings_rounded;
    if (title.contains('search') || title.contains('match')) {
      return Icons.search_rounded;
    }
    if (title.contains('received') || title.contains('response')) {
      return Icons.send_rounded;
    }
    return Icons.check_rounded;
  }

  IconData _detailIconForStep() {
    if (step.toolName != null && step.toolName!.isNotEmpty) {
      return Icons.storage_rounded;
    }
    final title = step.title.toLowerCase();
    if (title.contains('received')) return Icons.article_outlined;
    if (title.contains('response')) return Icons.chat_bubble_outline_rounded;
    return Icons.analytics_outlined;
  }

  String? _formatInputsInline(Map<String, dynamic>? inputs) {
    if (inputs == null || inputs.isEmpty) return null;
    final parts = inputs.entries
        .where((e) => e.value != null && '${e.value}'.isNotEmpty)
        .map((e) => '${e.key}: ${e.value}')
        .toList();
    if (parts.isEmpty) return null;
    return parts.join('  |  ');
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm:ss a').format(step.timestamp.toLocal());
    final hasError = step.error != null && step.error!.isNotEmpty;
    final (_, Color outcomeColor) = _outcomeColors(step.outcome);
    final inlineInputs = _formatInputsInline(step.validatedInputs);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hasError ? AppTheme.error : AppTheme.tealAccent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _iconForStep(hasError),
                    size: 14,
                    color: Colors.white,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.8,
                      color: AppTheme.tealAccent.withValues(alpha: 0.25),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 2 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          step.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        timeStr,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  if (step.summary.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      step.summary,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 7),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF4F8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1.5),
                          child: Icon(
                            _detailIconForStep(),
                            size: 14,
                            color: AppTheme.navyPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (step.toolName != null &&
                                  step.toolName!.isNotEmpty) ...[
                                Text(
                                  step.toolName!,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.navyPrimary,
                                  ),
                                ),
                                const Text(
                                  '|',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                              Text(
                                step.outcome,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: outcomeColor,
                                ),
                              ),
                              if (inlineInputs != null) ...[
                                const Text(
                                  '|',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                                Text(
                                  inlineInputs,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasError) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.errorSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cancel_rounded,
                            size: 15,
                            color: AppTheme.error,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Error: ${step.error}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color) _outcomeColors(String outcome) {
    final lower = outcome.toLowerCase();
    if (lower.contains('error') ||
        lower.contains('fail') ||
        lower.contains('reject')) {
      return (AppTheme.errorSurface, AppTheme.error);
    }
    if (lower.contains('stale') ||
        lower.contains('cancel') ||
        lower.contains('clarification') ||
        lower.contains('unsupported')) {
      return (AppTheme.warningSurface, AppTheme.warning);
    }
    if (lower.contains('success') ||
        lower.contains('confirm') ||
        lower.contains('maps_opened') ||
        lower.contains('selected') ||
        lower.contains('found')) {
      return (AppTheme.successSurface, AppTheme.success);
    }
    return (AppTheme.tealSurface, AppTheme.tealAccent);
  }
}
