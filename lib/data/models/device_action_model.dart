import 'json_helpers.dart';

/// Permitted maps directions action payload returned by the backend.
/// Never accepts arbitrary URLs from the LLM; coordinates are validated client-side.
class DirectionsActionModel {
  const DirectionsActionModel({
    required this.allowed,
    required this.type,
    this.orderId,
    this.restaurantId,
    this.restaurantName,
    this.latitude,
    this.longitude,
  });

  final bool allowed;
  final String type;
  final String? orderId;
  final String? restaurantId;
  final String? restaurantName;
  final double? latitude;
  final double? longitude;

  bool get hasValidCoordinates {
    final lat = latitude;
    final lng = longitude;
    if (lat == null || lng == null) return false;
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90.0 &&
        lat <= 90.0 &&
        lng >= -180.0 &&
        lng <= 180.0;
  }

  factory DirectionsActionModel.fromJson(Map<String, dynamic> json) {
    return DirectionsActionModel(
      allowed: JsonHelpers.requireBool(json, 'allowed', fallback: true),
      type: JsonHelpers.requireString(
        json,
        'type',
        fallback: 'open_directions',
      ),
      orderId: JsonHelpers.optionalString(json, 'orderId'),
      restaurantId: JsonHelpers.optionalString(json, 'restaurantId'),
      restaurantName: JsonHelpers.optionalString(json, 'restaurantName'),
      latitude: JsonHelpers.optionalDouble(json, 'latitude'),
      longitude: JsonHelpers.optionalDouble(json, 'longitude'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'allowed': allowed,
      'type': type,
      if (orderId != null) 'orderId': orderId,
      if (restaurantId != null) 'restaurantId': restaurantId,
      if (restaurantName != null) 'restaurantName': restaurantName,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    };
  }
}

/// Distinct Maps handoff outcome reported both to UI and to backend run logs.
enum MapsHandoffOutcome {
  mapsOpened('maps_opened', 'Maps opened'),
  browserFallbackOpened('browser_fallback_opened', 'Browser fallback opened'),
  couldNotOpen('failed', 'Could not open directions');

  const MapsHandoffOutcome(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class MapsLaunchResult {
  const MapsLaunchResult({
    required this.outcome,
    required this.message,
    this.restaurantName,
    this.latitude,
    this.longitude,
  });

  final MapsHandoffOutcome outcome;
  final String message;
  final String? restaurantName;
  final double? latitude;
  final double? longitude;

  bool get succeeded => outcome != MapsHandoffOutcome.couldNotOpen;
}

class DeviceActionReportRequest {
  const DeviceActionReportRequest({
    required this.sessionId,
    required this.action,
    required this.outcome,
    required this.message,
    required this.timestamp,
    this.orderId,
    this.restaurantId,
    this.latitude,
    this.longitude,
  });

  final String sessionId;
  final String action;
  final String outcome;
  final String message;
  final DateTime timestamp;
  final String? orderId;
  final String? restaurantId;
  final double? latitude;
  final double? longitude;

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'action': action,
      'outcome': outcome,
      'message': message,
      'timestamp': timestamp.toUtc().toIso8601String(),
      if (orderId != null) 'orderId': orderId,
      if (restaurantId != null) 'restaurantId': restaurantId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    };
  }

  /// Strict payload matching `POST /api/runs/:id/device-actions` on the Node.js backend.
  Map<String, dynamic> toBackendJson() {
    final backendOutcome = outcome == 'failed' ? 'directions_failed' : outcome;
    final trimmedMessage = message.trim();
    final details = trimmedMessage.length > 300
        ? trimmedMessage.substring(0, 300)
        : trimmedMessage;
    return {
      'sessionId': sessionId,
      'actionType': action,
      if (orderId != null && orderId!.isNotEmpty) 'orderId': orderId,
      'outcome': backendOutcome,
      'details': details,
    };
  }
}
