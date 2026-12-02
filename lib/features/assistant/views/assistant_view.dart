import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/mock_mode_banner.dart';
import '../controllers/assistant_controller.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/pocket_operator_header.dart';
import '../widgets/suggested_prompts_bar.dart';
import '../widgets/voice_composer.dart';

/// Main conversational AI meal ordering assistant screen.
class AssistantView extends GetView<AssistantController> {
  const AssistantView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PocketOperatorHeader.chatBackground,
      body: Column(
        children: [
          PocketOperatorHeader(
            onHistoryTap: controller.openOrderHistory,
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
                final items = controller.messages;
                final sending = controller.isSending.value;
                final activeId = controller.activeProposal.value?.id;
                final mapsResult = controller.lastMapsResult.value;

                return ListView.builder(
                  controller: controller.scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  itemCount: items.length + 1 + (sending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2E8F0).withValues(
                              alpha: 0.85,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'Today',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }
                    final msgIndex = index - 1;
                    if (msgIndex == items.length) {
                      return const _AssistantTypingIndicator();
                    }
                    final msg = items[msgIndex];
                    return ChatBubble(
                      message: msg,
                      activeProposalId: activeId,
                      lastMapsResult: mapsResult,
                      onReviewProposal: controller.openOrderReview,
                      onCancelProposal: controller.cancelProposalFromChat,
                      onRetryMessage: (text, reqId) => controller.sendMessage(
                        overrideText: text,
                        retryRequestId: reqId,
                      ),
                      onOpenDirections: (action, runId) => controller
                          .launchDirectionsFromAction(action, runId: runId),
                      onViewActivity: controller.openAgentActivity,
                    );
                  },
                );
              }),
            ),
          ),
          Obx(
            () => SuggestedPromptsBar(
              prompts: AssistantController.suggestedPrompts,
              enabled: !controller.isSending.value,
              onPromptTap: (prompt) =>
                  controller.sendMessage(overrideText: prompt),
            ),
          ),
          Obx(
            () => VoiceComposer(
              textController: controller.textController,
              hasInputText: controller.hasInputText.value,
              isSending: controller.isSending.value,
              isRecording: controller.isRecording.value,
              recordingSeconds: controller.recordingSeconds.value,
              voiceStatusMessage: controller.voiceStatusMessage.value,
              showSettingsAction:
                  controller.voicePermissionPermanentlyDenied.value,
              onSend: () => controller.sendMessage(),
              onToggleMic: controller.toggleVoiceRecording,
              onHoldStart: controller.startVoiceRecording,
              onHoldEnd: () => controller.stopVoiceRecording(),
              onDismissVoiceBanner: controller.dismissVoiceBanner,
              onOpenSettings: controller.openAppSettingsForMic,
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantTypingIndicator extends StatelessWidget {
  const _AssistantTypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.navyPrimary,
              ),
            ),
            SizedBox(width: 10),
            Text(
              'Pocket Operator is processing...',
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
