import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/agent_run_model.dart';
import '../../../data/repositories/assistant_repository.dart';

/// ViewModel/Controller for inspecting observable backend agent runs, tool
/// calls, validated inputs, outcomes, and timestamps.
class AgentActivityController extends GetxController {
  AgentActivityController({required this._assistantRepository});

  final AssistantRepository _assistantRepository;

  final Rxn<AgentRunModel> run = Rxn<AgentRunModel>();
  final RxList<String> recentRunIds = <String>[].obs;
  final RxnString selectedRunId = RxnString();
  final RxBool isLoading = false.obs;
  final RxnString errorMessage = RxnString();

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    String? initialRunId;
    if (args is Map && args['runId'] is String) {
      initialRunId = args['runId'] as String;
    }

    final recent = _assistantRepository.recentRunIds;
    recentRunIds.assignAll(recent);

    selectedRunId.value =
        initialRunId ??
        _assistantRepository.activeRunId ??
        (recent.isNotEmpty ? recent.first : null);

    if (selectedRunId.value != null && selectedRunId.value!.isNotEmpty) {
      loadRun(selectedRunId.value!);
    }
  }

  Future<void> loadRun(String runId) async {
    selectedRunId.value = runId;
    isLoading.value = true;
    errorMessage.value = null;

    try {
      final fetched = await _assistantRepository.fetchRun(runId);
      run.value = fetched;
      if (!recentRunIds.contains(runId)) {
        recentRunIds.insert(0, runId);
      }
    } on AppException catch (e) {
      errorMessage.value = e.message;
    } catch (_) {
      errorMessage.value = 'Unable to load agent activity trace.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshCurrentRun() async {
    final id = selectedRunId.value;
    if (id != null && id.isNotEmpty) {
      await loadRun(id);
    }
  }

  Future<void> copyTraceJson() async {
    final current = run.value;
    if (current == null) return;
    final pretty = const JsonEncoder.withIndent('  ').convert(current.toJson());
    await Clipboard.setData(ClipboardData(text: pretty));
    Get.snackbar(
      'Trace Copied',
      'Exported run trace JSON (${current.id}) to clipboard.',
      snackPosition: SnackPosition.TOP,
    );
  }
}
