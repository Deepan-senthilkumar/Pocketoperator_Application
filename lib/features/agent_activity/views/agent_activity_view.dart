import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/mock_mode_banner.dart';
import '../../../core/widgets/state_views.dart';
import '../../../data/models/agent_run_model.dart';
import '../../assistant/widgets/pocket_operator_header.dart';
import '../controllers/agent_activity_controller.dart';
import '../widgets/agent_step_tile.dart';

/// Displays observable backend agent workflow runs, tool invocations,
/// validated inputs, outcomes, and timestamps.
class AgentActivityView extends GetView<AgentActivityController> {
  const AgentActivityView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PocketOperatorHeader.chatBackground,
      body: Column(
        children: [
          PocketOperatorHeader(
            title: 'Agent Activity',
            subtitle: 'Execution details of your last request',
            showBackButton: true,
            onBackTap: () => Get.back(),
            onRefreshTap: controller.refreshCurrentRun,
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
                final selected = controller.selectedRunId.value;
                if (selected == null || selected.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.account_tree_outlined,
                    title: 'No Agent Runs Yet',
                    subtitle: 'Send a meal or directions request in Pocket Operator to inspect tool execution and decision summaries.',
                    actionLabel: 'Back to Assistant',
                    onAction: () => Get.back(),
                  );
                }

                if (controller.isLoading.value &&
                    controller.run.value == null) {
                  return const LoadingStateView(
                    message: 'Loading observable run trace...',
                  );
                }

                if (controller.errorMessage.value != null &&
                    controller.run.value == null) {
                  return ErrorStateView(
                    title: 'Could Not Load Run Trace',
                    message: controller.errorMessage.value!,
                    onRetry: controller.refreshCurrentRun,
                  );
                }

                final currentRun = controller.run.value;
                if (currentRun == null) {
                  return const SizedBox.shrink();
                }

                return RefreshIndicator(
                  color: AppTheme.tealAccent,
                  onRefresh: controller.refreshCurrentRun,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                    children: [
                      _RunSummaryCard(run: currentRun),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(18),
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
                            const Row(
                              children: [
                                Icon(
                                  Icons.timeline_rounded,
                                  size: 16,
                                  color: AppTheme.tealAccent,
                                ),
                                SizedBox(width: 7),
                                Text(
                                  'Observable Execution Steps',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Divider(height: 1),
                            const SizedBox(height: 14),
                            for (var i = 0; i < currentRun.steps.length; i++)
                              AgentStepTile(
                                step: currentRun.steps[i],
                                isLast: i == currentRun.steps.length - 1,
                              ),
                          ],
                        ),
                      ),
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

class _RunSummaryCard extends StatelessWidget {
  const _RunSummaryCard({required this.run});

  final AgentRunModel run;

  @override
  Widget build(BuildContext context) {
    final isCompleted = run.status.toLowerCase() == 'completed';

    return Container(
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
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.tealSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.restaurant_rounded,
              color: AppTheme.tealAccent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Request',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
                Text(
                  (run.userMessage != null && run.userMessage!.isNotEmpty)
                      ? run.userMessage!
                      : 'Order execution trace',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'Status',
                style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? AppTheme.successSurface
                      : AppTheme.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.sync_rounded,
                      size: 13,
                      color: isCompleted
                          ? AppTheme.success
                          : AppTheme.tealAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      run.status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isCompleted
                            ? AppTheme.success
                            : AppTheme.tealAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
