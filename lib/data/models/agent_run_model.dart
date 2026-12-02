import 'json_helpers.dart';

/// Single observable tool or state-transition step in an agent run.
class AgentStepModel {
  const AgentStepModel({
    required this.stepNumber,
    required this.title,
    required this.outcome,
    required this.summary,
    required this.timestamp,
    this.toolName,
    this.validatedInputs,
    this.error,
  });

  final int stepNumber;
  final String title;
  final String? toolName;
  final Map<String, dynamic>? validatedInputs;
  final String outcome;
  final String summary;
  final DateTime timestamp;
  final String? error;

  factory AgentStepModel.fromJson(Map<String, dynamic> json, {int index = 1}) {
    return AgentStepModel(
      stepNumber: JsonHelpers.requireNum(
        json,
        'stepNumber',
        fallback: index,
      ).toInt(),
      title: JsonHelpers.requireString(json, 'title', fallback: 'Agent step'),
      toolName: JsonHelpers.optionalString(json, 'toolName'),
      validatedInputs: JsonHelpers.asNullableMap(json['validatedInputs']),
      outcome: JsonHelpers.requireString(
        json,
        'outcome',
        fallback: 'completed',
      ),
      summary: JsonHelpers.requireString(json, 'summary', fallback: ''),
      timestamp: JsonHelpers.parseDateTime(json['timestamp']),
      error: JsonHelpers.optionalString(json, 'error'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'stepNumber': stepNumber,
      'title': title,
      if (toolName != null) 'toolName': toolName,
      if (validatedInputs != null) 'validatedInputs': validatedInputs,
      'outcome': outcome,
      'summary': summary,
      'timestamp': timestamp.toUtc().toIso8601String(),
      if (error != null) 'error': error,
    };
  }
}

/// Observable agent run trace returned by `GET /api/runs/:id`.
class AgentRunModel {
  const AgentRunModel({
    required this.id,
    required this.sessionId,
    required this.status,
    required this.summary,
    required this.createdAt,
    required this.updatedAt,
    required this.steps,
    this.userMessage,
    this.error,
  });

  final String id;
  final String sessionId;
  final String status;
  final String? userMessage;
  final String summary;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AgentStepModel> steps;
  final String? error;

  factory AgentRunModel.fromJson(Map<String, dynamic> json) {
    final createdAt = JsonHelpers.parseDateTime(
      json['createdAt'] ?? json['startedAt'],
    );
    final updatedAt = JsonHelpers.parseDateTime(
      json['updatedAt'] ??
          json['completedAt'] ??
          json['createdAt'] ??
          json['startedAt'],
      fallback: createdAt,
    );

    final rawSteps = json['steps'] is List ? json['steps'] as List : const [];
    final steps = <AgentStepModel>[];
    for (var i = 0; i < rawSteps.length; i++) {
      final map = JsonHelpers.asNullableMap(rawSteps[i]);
      if (map != null) {
        steps.add(AgentStepModel.fromJson(map, index: i + 1));
      }
    }
    if (steps.isEmpty) {
      steps.addAll(_buildStepsFromBackendTrace(json, fallbackTime: createdAt));
    }

    final errorMeta = JsonHelpers.asNullableMap(json['errorMetadata']);
    final errorMsg =
        JsonHelpers.optionalString(json, 'error') ??
        (errorMeta != null
            ? JsonHelpers.optionalString(errorMeta, 'message')
            : null);

    final id =
        JsonHelpers.optionalString(json, 'id') ??
        JsonHelpers.requireString(json, 'runId');
    final summary =
        JsonHelpers.optionalString(json, 'summary') ??
        JsonHelpers.optionalString(json, 'decisionSummary') ??
        '';

    return AgentRunModel(
      id: id,
      sessionId: JsonHelpers.requireString(json, 'sessionId', fallback: ''),
      status: JsonHelpers.requireString(json, 'status', fallback: 'completed'),
      userMessage: JsonHelpers.optionalString(json, 'userMessage'),
      summary: summary,
      createdAt: createdAt,
      updatedAt: updatedAt,
      steps: steps,
      error: errorMsg,
    );
  }

  static List<AgentStepModel> _buildStepsFromBackendTrace(
    Map<String, dynamic> json, {
    required DateTime fallbackTime,
  }) {
    final toolLogs = json['toolLogs'] is List
        ? json['toolLogs'] as List
        : const [];
    final deviceActions = json['deviceActions'] is List
        ? json['deviceActions'] as List
        : const [];
    final transitions = json['stateTransitions'] is List
        ? json['stateTransitions'] as List
        : const [];

    final entries = <({DateTime at, int order, AgentStepModel step})>[];

    for (final raw in transitions) {
      final t = JsonHelpers.asNullableMap(raw);
      if (t == null) continue;
      final toState = JsonHelpers.requireString(t, 'to', fallback: 'updated');
      final includeTransition =
          toolLogs.isEmpty ||
          toState == 'received' ||
          toState == 'awaiting_approval' ||
          toState == 'awaiting_clarification' ||
          toState == 'completed' ||
          toState == 'failed';
      if (!includeTransition) continue;

      final at = JsonHelpers.parseDateTime(t['at'], fallback: fallbackTime);
      entries.add((
        at: at,
        order: 0,
        step: AgentStepModel(
          stepNumber: 0,
          title: _transitionTitle(toState),
          outcome: toState,
          summary: JsonHelpers.requireString(t, 'reason', fallback: ''),
          timestamp: at,
        ),
      ));
    }

    for (final raw in toolLogs) {
      final log = JsonHelpers.asNullableMap(raw);
      if (log == null) continue;
      final toolName = JsonHelpers.optionalString(log, 'toolName') ?? 'tool';
      final status = JsonHelpers.requireString(
        log,
        'status',
        fallback: 'completed',
      );
      final outcomeMap = JsonHelpers.asNullableMap(log['sanitizedOutcome']);
      final at = JsonHelpers.parseDateTime(
        log['createdAt'],
        fallback: fallbackTime,
      );
      final durationMs = JsonHelpers.optionalDouble(log, 'durationMs')?.toInt();
      final errorCode = JsonHelpers.optionalString(log, 'errorCode');
      final errDetail = outcomeMap != null
          ? JsonHelpers.optionalString(outcomeMap, 'error')
          : null;

      entries.add((
        at: at,
        order: 1,
        step: AgentStepModel(
          stepNumber: 0,
          title: '$toolName executed',
          toolName: toolName,
          validatedInputs: JsonHelpers.asNullableMap(log['validatedArgs']),
          outcome: status,
          summary: _summarizeToolOutcome(
            toolName: toolName,
            outcomeMap: outcomeMap,
            durationMs: durationMs,
          ),
          timestamp: at,
          error: errorCode ?? errDetail,
        ),
      ));
    }

    for (final raw in deviceActions) {
      final act = JsonHelpers.asNullableMap(raw);
      if (act == null) continue;
      final actionType =
          JsonHelpers.optionalString(act, 'actionType') ?? 'open_directions';
      final outcome = JsonHelpers.requireString(
        act,
        'outcome',
        fallback: 'completed',
      );
      final details = JsonHelpers.requireString(act, 'details', fallback: '');
      final orderId = JsonHelpers.optionalString(act, 'orderId');
      final at = JsonHelpers.parseDateTime(
        act['reportedAt'],
        fallback: fallbackTime,
      );

      entries.add((
        at: at,
        order: 2,
        step: AgentStepModel(
          stepNumber: 0,
          title: 'Maps handoff attempted',
          toolName: actionType,
          validatedInputs: orderId != null ? {'orderId': orderId} : null,
          outcome: outcome,
          summary: details,
          timestamp: at,
          error: outcome.contains('fail') && details.isNotEmpty
              ? details
              : null,
        ),
      ));
    }

    entries.sort((a, b) {
      final timeCmp = a.at.compareTo(b.at);
      return timeCmp != 0 ? timeCmp : a.order.compareTo(b.order);
    });

    return [
      for (var i = 0; i < entries.length; i++)
        AgentStepModel(
          stepNumber: i + 1,
          title: entries[i].step.title,
          toolName: entries[i].step.toolName,
          validatedInputs: entries[i].step.validatedInputs,
          outcome: entries[i].step.outcome,
          summary: entries[i].step.summary,
          timestamp: entries[i].step.timestamp,
          error: entries[i].step.error,
        ),
    ];
  }

  static String _transitionTitle(String state) {
    switch (state) {
      case 'received':
        return 'User request received';
      case 'awaiting_approval':
        return 'Awaiting user approval';
      case 'awaiting_clarification':
        return 'Clarification requested';
      case 'completed':
        return 'Run completed';
      case 'failed':
        return 'Run failed';
      default:
        return 'State: $state';
    }
  }

  static String _summarizeToolOutcome({
    required String toolName,
    Map<String, dynamic>? outcomeMap,
    int? durationMs,
  }) {
    final suffix = durationMs != null ? ' (${durationMs}ms)' : '';
    if (outcomeMap == null) {
      return 'Tool $toolName finished$suffix.';
    }
    final err = JsonHelpers.optionalString(outcomeMap, 'error');
    if (err != null) return err;

    if (toolName == 'search_menu') {
      final items = outcomeMap['items'];
      final count = items is List ? items.length : 0;
      return 'Found $count matching item(s)$suffix.';
    }
    if (toolName == 'prepare_order') {
      final prop = JsonHelpers.asNullableMap(outcomeMap['proposal']);
      final id = prop != null ? JsonHelpers.optionalString(prop, 'id') : null;
      return id != null
          ? 'Prepared sandbox pickup proposal $id$suffix.'
          : 'Prepared sandbox pickup proposal$suffix.';
    }
    if (toolName == 'get_last_order') {
      final found = outcomeMap['found'] == true;
      return found
          ? 'Loaded last confirmed sandbox order$suffix.'
          : 'No confirmed sandbox order found$suffix.';
    }
    if (toolName == 'open_directions') {
      return 'Prepared Maps handoff coordinates$suffix.';
    }
    return 'Tool $toolName completed$suffix.';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sessionId': sessionId,
      'status': status,
      if (userMessage != null) 'userMessage': userMessage,
      'summary': summary,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'steps': steps.map((s) => s.toJson()).toList(),
      if (error != null) 'error': error,
    };
  }
}
