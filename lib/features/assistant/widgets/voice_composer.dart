import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

/// Bottom input bar combining an always-available editable text field,
/// a push-to-talk microphone button (press-and-hold or tap-to-toggle),
/// visible recording indicator/duration, and send button.
class VoiceComposer extends StatelessWidget {
  const VoiceComposer({
    super.key,
    required this.textController,
    required this.hasInputText,
    required this.isSending,
    required this.isRecording,
    required this.recordingSeconds,
    required this.voiceStatusMessage,
    required this.showSettingsAction,
    required this.onSend,
    required this.onToggleMic,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onDismissVoiceBanner,
    required this.onOpenSettings,
  });

  final TextEditingController textController;
  final bool hasInputText;
  final bool isSending;
  final bool isRecording;
  final int recordingSeconds;
  final String? voiceStatusMessage;
  final bool showSettingsAction;
  final VoidCallback onSend;
  final VoidCallback onToggleMic;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onDismissVoiceBanner;
  final VoidCallback onOpenSettings;

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isRecording) _buildRecordingBanner(),
              if (!isRecording && voiceStatusMessage != null)
                _buildVoiceErrorBanner(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isRecording
                              ? AppTheme.error
                              : AppTheme.border,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: textController,
                              minLines: 1,
                              maxLines: 4,
                              style: const TextStyle(fontSize: 14),
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) {
                                if (!isSending && hasInputText) {
                                  onSend();
                                }
                              },
                              decoration: InputDecoration(
                                filled: false,
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 8,
                                ),
                                hintText: isRecording
                                    ? 'Listening (English)...'
                                    : 'Type a message...',
                              ),
                            ),
                          ),
                          if (hasInputText)
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: 'Clear text',
                              onPressed: textController.clear,
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          const SizedBox(width: 4),
                          _buildPushToTalkButton(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 46,
                    width: 46,
                    child: IconButton.filled(
                      key: const Key('send_message_button'),
                      onPressed: (!isSending && hasInputText) ? onSend : null,
                      tooltip: 'Send message',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.tealAccent,
                        disabledBackgroundColor: const Color(0xFFE2E8F0),
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                      ),
                      icon: Icon(
                        Icons.send_rounded,
                        size: 20,
                        color: (!isSending && hasInputText)
                            ? Colors.white
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPushToTalkButton() {
    return GestureDetector(
      key: const Key('push_to_talk_button'),
      onTap: isSending ? null : onToggleMic,
      onLongPressStart: isSending ? null : (_) => onHoldStart(),
      onLongPressEnd: isSending ? null : (_) => onHoldEnd(),
      child: Tooltip(
        message: isRecording
            ? 'Stop listening'
            : 'Push to talk (hold or tap to speak in English)',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: isRecording ? AppTheme.error : AppTheme.tealAccent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isRecording ? Icons.stop_rounded : Icons.mic_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildRecordingBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.errorSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.fiber_manual_record,
            color: AppTheme.error,
            size: 12,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Recording English speech • ${_formatDuration(recordingSeconds)}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.error,
              ),
            ),
          ),
          TextButton(
            onPressed: onToggleMic,
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.error,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Stop'),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceErrorBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.warningSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mic_off_outlined, size: 16, color: AppTheme.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              voiceStatusMessage!,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.warning,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (showSettingsAction)
            TextButton(
              onPressed: onOpenSettings,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.navyPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
              ),
              child: const Text('Settings'),
            ),
          IconButton(
            onPressed: onDismissVoiceBanner,
            icon: const Icon(Icons.close, size: 16, color: AppTheme.warning),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
