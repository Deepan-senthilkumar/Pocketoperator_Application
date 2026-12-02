import 'json_helpers.dart';

/// Backend health status returned by `GET /api/health`.
class HealthResponseModel {
  const HealthResponseModel({
    required this.status,
    required this.database,
    required this.llmConfigured,
    required this.timestamp,
    this.mode,
  });

  final String status;
  final String database;
  final bool llmConfigured;
  final DateTime timestamp;
  final String? mode;

  bool get isHealthy => status.toLowerCase() == 'ok' || status == 'healthy';

  factory HealthResponseModel.fromJson(Map<String, dynamic> json) {
    final dbMap = JsonHelpers.asNullableMap(json['database']);
    final dbStatus = dbMap != null
        ? (JsonHelpers.optionalString(dbMap, 'state') ??
              (JsonHelpers.requireBool(dbMap, 'connected', fallback: false)
                  ? 'connected'
                  : 'disconnected'))
        : JsonHelpers.requireString(json, 'database', fallback: 'connected');

    final llmMap = JsonHelpers.asNullableMap(json['llm']);
    final llmConfigured = json.containsKey('llmConfigured')
        ? JsonHelpers.requireBool(json, 'llmConfigured', fallback: false)
        : (llmMap != null &&
              !JsonHelpers.requireBool(llmMap, 'isMock', fallback: true) &&
              JsonHelpers.optionalString(llmMap, 'model') != 'unconfigured');

    final mode =
        JsonHelpers.optionalString(json, 'mode') ??
        (llmMap != null
            ? JsonHelpers.optionalString(llmMap, 'provider')
            : null);

    return HealthResponseModel(
      status: JsonHelpers.requireString(json, 'status', fallback: 'ok'),
      database: dbStatus,
      llmConfigured: llmConfigured,
      timestamp: JsonHelpers.parseDateTime(json['timestamp']),
      mode: mode,
    );
  }
}
