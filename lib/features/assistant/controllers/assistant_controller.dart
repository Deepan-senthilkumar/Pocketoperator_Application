import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/services/speech_service.dart';
import '../../../core/utils/language_helper.dart';
import '../../../data/models/chat_message_model.dart';
import '../../../data/models/chat_response_model.dart';
import '../../../data/models/device_action_model.dart';
import '../../../data/models/order_model.dart';
import '../../../data/models/proposal_model.dart';
import '../../../data/repositories/assistant_repository.dart';

/// ViewModel/Controller for the conversational Assistant screen.
/// Manages chat turns, voice recognition lifecycle, app background/resume
/// safety, and active proposal recovery without storing raw audio.
class AssistantController extends GetxController with WidgetsBindingObserver {
  AssistantController({
    required this._assistantRepository,
    required this._speechService,
    required this._mapsService,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final AssistantRepository _assistantRepository;
  final SpeechService _speechService;
  final MapsService _mapsService;
  final Uuid _uuid;

  final TextEditingController textController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final RxList<ChatMessageModel> messages = <ChatMessageModel>[].obs;
  final RxBool isSending = false.obs;
  final RxBool isRestoringProposal = false.obs;
  final RxBool hasInputText = false.obs;

  final RxBool isRecording = false.obs;
  final RxInt recordingSeconds = 0.obs;
  final RxnString voiceStatusMessage = RxnString();
  final RxBool voicePermissionPermanentlyDenied = false.obs;

  final Rxn<ProposalModel> activeProposal = Rxn<ProposalModel>();
  final RxnString latestRunId = RxnString();
  final Rxn<MapsLaunchResult> lastMapsResult = Rxn<MapsLaunchResult>();
  AppLanguage lastUserLanguage = AppLanguage.en;

  static const List<String> suggestedPrompts = [
    'Find the cheapest vegetarian lunch within 200 rupees.',
    'Find a non-vegetarian meal within 250 rupees.',
    'Open directions for my last order.',
  ];

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    textController.addListener(_onTextChanged);
    latestRunId.value = _assistantRepository.activeRunId;
    final savedHistory = _assistantRepository.loadChatHistory();
    if (savedHistory.isNotEmpty) {
      messages.assignAll(savedHistory);
      final lastUserMsg = savedHistory.reversed
          .where((m) => m.sender == ChatMessageSender.user)
          .firstOrNull;
      if (lastUserMsg != null) {
        lastUserLanguage = LanguageHelper.detect(lastUserMsg.text);
      }
      _scrollToBottom();
    } else {
      _seedWelcomeMessage();
    }
    restorePendingProposalIfNeeded();
  }

  void _onTextChanged() {
    final notEmpty = textController.text.trim().isNotEmpty;
    if (hasInputText.value != notEmpty) {
      hasInputText.value = notEmpty;
    }
  }

  void _seedWelcomeMessage() {
    if (messages.isNotEmpty) return;
    messages.add(
      ChatMessageModel(
        id: 'welcome_msg',
        sender: ChatMessageSender.assistant,
        text: 'Hi! What would you like to eat?',
        timestamp: DateTime.now(),
        responseType: ChatResponseType.message,
      ),
    );
  }

  /// Restores an active pending proposal from the backend on startup or resume
  /// so a prepared order is never silently lost.
  Future<void> restorePendingProposalIfNeeded() async {
    final proposalId = _assistantRepository.activeProposalId;
    if (proposalId == null || proposalId.isEmpty) {
      activeProposal.value = null;
      return;
    }

    isRestoringProposal.value = true;
    try {
      final restored = await _assistantRepository.restorePendingProposal();
      if (restored != null && restored.isPending) {
        activeProposal.value = restored;
      } else {
        activeProposal.value = null;
        _clearProposalFromMessages(proposalId);
        _persistChatHistory();
      }
    } catch (_) {
      // Keep persisted ID intact on transient network failure so next resume
      // or manual refresh can still recover it from the backend.
    } finally {
      isRestoringProposal.value = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (isRecording.value || _speechService.isListening) {
        stopVoiceRecording(notifyIfEmpty: false, cancel: true);
      }
    } else if (state == AppLifecycleState.resumed) {
      if (isRecording.value && !_speechService.isListening) {
        isRecording.value = false;
        recordingSeconds.value = 0;
      }
      restorePendingProposalIfNeeded();
    }
  }

  /// Sends a text request to `/api/agent/chat`. Also used by suggested prompts
  /// and retry buttons so every prompt flows through the backend.
  Future<void> sendMessage({
    String? overrideText,
    String? retryRequestId,
  }) async {
    if (isSending.value) return;

    if (isRecording.value) {
      await stopVoiceRecording(notifyIfEmpty: false);
    }

    final text = (overrideText ?? textController.text).trim();
    if (text.isEmpty) return;

    lastUserLanguage = LanguageHelper.detect(text, fallback: lastUserLanguage);

    final isRetry = retryRequestId != null && retryRequestId.isNotEmpty;
    final requestId = retryRequestId ?? 'req_${_uuid.v4()}';

    if (!isRetry) {
      if (overrideText == null) {
        textController.clear();
      }
      messages.add(
        ChatMessageModel(
          id: 'user_${_uuid.v4()}',
          sender: ChatMessageSender.user,
          text: text,
          timestamp: DateTime.now(),
        ),
      );
      _persistChatHistory();
      _scrollToBottom();
    } else {
      // Remove the transient error bubble being retried.
      messages.removeWhere(
        (m) => m.isError && m.retryRequestId == retryRequestId,
      );
    }

    isSending.value = true;
    try {
      final response = await _assistantRepository.sendChat(
        message: text,
        requestId: requestId,
      );

      latestRunId.value = response.runId;

      if (response.proposal != null && response.proposal!.isPending) {
        activeProposal.value = response.proposal;
      }

      messages.add(
        ChatMessageModel(
          id: 'asst_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: response.message,
          timestamp: DateTime.now(),
          responseType: response.type,
          runId: response.runId,
          proposal: response.proposal,
          order: response.order,
          directionsAction: response.directionsAction,
        ),
      );
      _persistChatHistory();
      _scrollToBottom();

      // If backend explicitly authorized a directions handoff (e.g. "Open
      // directions for my last order"), execute Maps handoff cleanly.
      if (response.type == ChatResponseType.directions &&
          response.directionsAction != null &&
          response.directionsAction!.allowed) {
        await launchDirectionsFromAction(
          response.directionsAction!,
          runId: response.runId,
        );
      }
    } on AppException catch (e) {
      messages.add(
        ChatMessageModel(
          id: 'err_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.friendlyErrorMessage(
            lastUserLanguage,
            code: e.code,
            fallback: e.message,
          ),
          timestamp: DateTime.now(),
          isError: true,
          retryRequestId: requestId,
          retryMessageText: text,
        ),
      );
      _scrollToBottom();
    } catch (_) {
      messages.add(
        ChatMessageModel(
          id: 'err_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.genericChatErrorMessage(lastUserLanguage),
          timestamp: DateTime.now(),
          isError: true,
          retryRequestId: requestId,
          retryMessageText: text,
        ),
      );
      _scrollToBottom();
    } finally {
      isSending.value = false;
    }
  }

  /// Launches Maps using validated backend coordinates and reports the
  /// observed outcome to the backend run trace.
  Future<MapsLaunchResult> launchDirectionsFromAction(
    DirectionsActionModel action, {
    String? runId,
  }) async {
    final result = await _mapsService.openDirections(
      latitude: action.latitude,
      longitude: action.longitude,
      restaurantName: action.restaurantName,
    );
    lastMapsResult.value = result;

    if (runId != null && runId.isNotEmpty) {
      try {
        await _assistantRepository.reportDirectionsOutcome(
          runId: runId,
          result: result,
          orderId: action.orderId,
          restaurantId: action.restaurantId,
        );
      } catch (_) {
        // Reporting failure must never crash or trigger duplicate orders.
      }
    }
    return result;
  }

  /// Starts English speech recognition; populates the editable text field
  /// without ever auto-submitting.
  Future<void> startVoiceRecording() async {
    if (isRecording.value || isSending.value) return;

    voiceStatusMessage.value = null;
    voicePermissionPermanentlyDenied.value = false;

    final startResult = await _speechService.startListening(
      onTranscript: (words) {
        textController.value = TextEditingValue(
          text: words,
          selection: TextSelection.collapsed(offset: words.length),
        );
      },
      onDurationChanged: (seconds) {
        recordingSeconds.value = seconds;
      },
      onListeningChanged: (listening) {
        isRecording.value = listening;
        if (!listening) {
          recordingSeconds.value = 0;
        }
      },
      onError: (message) {
        voiceStatusMessage.value = message;
      },
      onEmptyResult: () {
        voiceStatusMessage.value = 'No speech was captured. Hold or tap the mic to try again, or type your request.';
      },
    );

    if (!startResult.isStarted) {
      isRecording.value = false;
      recordingSeconds.value = 0;
      voiceStatusMessage.value = startResult.message;
      voicePermissionPermanentlyDenied.value =
          startResult.status == SpeechStartStatus.permissionPermanentlyDenied;
    }
  }

  Future<void> stopVoiceRecording({
    bool notifyIfEmpty = true,
    bool cancel = false,
  }) async {
    await _speechService.stopListening(
      notifyIfEmpty: notifyIfEmpty,
      cancel: cancel,
    );
    isRecording.value = false;
    recordingSeconds.value = 0;
  }

  Future<void> toggleVoiceRecording() async {
    if (isRecording.value) {
      await stopVoiceRecording();
    } else {
      await startVoiceRecording();
    }
  }

  void dismissVoiceBanner() {
    voiceStatusMessage.value = null;
    voicePermissionPermanentlyDenied.value = false;
  }

  Future<void> openAppSettingsForMic() => openAppSettings();

  /// Called by [OrderReviewController] when a proposal is confirmed or cancelled.
  void handleProposalResolved({
    OrderModel? confirmedOrder,
    ProposalModel? replacementProposal,
    bool cancelled = false,
    String? runId,
  }) {
    if (runId != null && runId.isNotEmpty) {
      latestRunId.value = runId;
    }

    final previousActiveId = activeProposal.value?.id;
    if (replacementProposal != null && replacementProposal.isPending) {
      if (previousActiveId != null) {
        _replaceProposalInMessages(previousActiveId, replacementProposal);
      }
      activeProposal.value = replacementProposal;
      return;
    }

    activeProposal.value = null;

    if (confirmedOrder != null) {
      _clearProposalFromMessages(confirmedOrder.proposalId);
      messages.add(
        ChatMessageModel(
          id: 'conf_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.orderConfirmedMessage(lastUserLanguage),
          timestamp: DateTime.now(),
          responseType: ChatResponseType.message,
          runId: confirmedOrder.runId ?? runId,
          order: confirmedOrder,
        ),
      );
      _persistChatHistory();
      _scrollToBottom();
    } else if (cancelled) {
      if (previousActiveId != null) {
        _clearProposalFromMessages(previousActiveId);
      }
      messages.add(
        ChatMessageModel(
          id: 'canc_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.proposalCancelledMessage(lastUserLanguage),
          timestamp: DateTime.now(),
          responseType: ChatResponseType.message,
          runId: runId,
        ),
      );
      _persistChatHistory();
      _scrollToBottom();
    } else if (previousActiveId != null) {
      _clearProposalFromMessages(previousActiveId);
      _persistChatHistory();
    }
  }

  /// Cancels a pending proposal directly from its inline chat card and removes
  /// the proposal card from the chat timeline only after cancellation succeeds.
  Future<void> cancelProposalFromChat(ProposalModel proposal) async {
    if (isSending.value) return;
    isSending.value = true;
    try {
      final result = await _assistantRepository.cancelProposal(proposal.id);
      _clearProposalFromMessages(proposal.id);
      if (activeProposal.value?.id == proposal.id) {
        activeProposal.value = null;
      }
      messages.add(
        ChatMessageModel(
          id: 'canc_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.proposalCancelledMessage(lastUserLanguage),
          timestamp: DateTime.now(),
          responseType: ChatResponseType.message,
          runId: result.runId ?? proposal.runId,
        ),
      );
      _persistChatHistory();
      _scrollToBottom();
    } on AppException catch (e) {
      if (e.code == 'PROPOSAL_NOT_PENDING' ||
          e.code == 'PROPOSAL_ALREADY_CONFIRMED' ||
          e.code == 'PROPOSAL_NOT_FOUND' ||
          e.code == 'SESSION_MISMATCH') {
        _clearProposalFromMessages(proposal.id);
        if (activeProposal.value?.id == proposal.id) {
          activeProposal.value = null;
        }
        _persistChatHistory();
        return;
      }
      messages.add(
        ChatMessageModel(
          id: 'canc_err_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.friendlyErrorMessage(
            lastUserLanguage,
            code: e.code,
            fallback: e.message,
          ),
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      _scrollToBottom();
    } catch (_) {
      messages.add(
        ChatMessageModel(
          id: 'canc_err_${_uuid.v4()}',
          sender: ChatMessageSender.assistant,
          text: LanguageHelper.cancelErrorMessage(lastUserLanguage),
          timestamp: DateTime.now(),
          isError: true,
        ),
      );
      _scrollToBottom();
    } finally {
      isSending.value = false;
    }
  }

  void _replaceProposalInMessages(
    String oldProposalId,
    ProposalModel replacement,
  ) {
    bool changed = false;
    for (var i = 0; i < messages.length; i++) {
      final msg = messages[i];
      if (msg.proposal?.id == oldProposalId) {
        messages[i] = msg.copyWith(proposal: replacement);
        changed = true;
      }
    }
    if (changed) {
      messages.refresh();
      _persistChatHistory();
    }
  }

  void _clearProposalFromMessages(String proposalId) {
    bool changed = false;
    for (var i = 0; i < messages.length; i++) {
      final msg = messages[i];
      if (msg.proposal?.id == proposalId) {
        messages[i] = msg.copyWith(clearProposal: true);
        changed = true;
      }
    }
    if (changed) {
      messages.refresh();
    }
  }

  void _persistChatHistory() {
    _assistantRepository.saveChatHistory(messages);
  }

  void openOrderReview([ProposalModel? proposal]) {
    final target = proposal ?? activeProposal.value;
    Get.toNamed(
      AppRoutes.orderReview,
      arguments: {'proposal': target, 'proposalId': target?.id},
    );
  }

  void openOrderHistory() {
    Get.toNamed(AppRoutes.orderHistory);
  }

  void openAgentActivity([String? runId]) {
    Get.toNamed(
      AppRoutes.agentActivity,
      arguments: {'runId': runId ?? latestRunId.value},
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    textController.removeListener(_onTextChanged);
    textController.dispose();
    scrollController.dispose();
    _speechService.cancelSession();
    super.onClose();
  }
}
