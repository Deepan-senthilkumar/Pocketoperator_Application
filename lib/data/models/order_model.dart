import 'json_helpers.dart';

/// Confirmed sandbox pickup order saved by the backend.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.proposalId,
    required this.itemId,
    required this.itemName,
    required this.restaurantId,
    required this.restaurantName,
    required this.vegetarian,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.currency,
    required this.status,
    required this.sandbox,
    required this.createdAt,
    this.sessionId,
    this.runId,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String proposalId;
  final String? sessionId;
  final String? runId;
  final String itemId;
  final String itemName;
  final String restaurantId;
  final String restaurantName;
  final bool vegetarian;
  final int quantity;
  final num unitPrice;
  final num total;
  final String currency;
  final String status;
  final bool sandbox;
  final double? latitude;
  final double? longitude;
  final DateTime createdAt;

  String get dietaryLabel => vegetarian ? 'Vegetarian' : 'Non-Vegetarian';
  String get formattedTotal =>
      JsonHelpers.formatPrice(total, currency: currency);

  String get formattedStatus {
    switch (status) {
      case 'sandbox_confirmed':
      case 'sandbox_order_saved':
      case 'confirmed':
        return 'Sandbox Confirmed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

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

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final qty = JsonHelpers.requireNum(json, 'quantity', fallback: 1).toInt();
    final unit = JsonHelpers.requireNum(
      json,
      'unitPrice',
      fallback: JsonHelpers.optionalDouble(json, 'total') ?? 0,
    );
    final total = JsonHelpers.requireNum(json, 'total', fallback: unit * qty);
    return OrderModel(
      id: JsonHelpers.requireString(json, 'id'),
      proposalId: JsonHelpers.requireString(json, 'proposalId', fallback: ''),
      sessionId: JsonHelpers.optionalString(json, 'sessionId'),
      runId: JsonHelpers.optionalString(json, 'runId'),
      itemId: JsonHelpers.requireString(json, 'itemId', fallback: ''),
      itemName: JsonHelpers.requireString(json, 'itemName'),
      restaurantId: JsonHelpers.requireString(
        json,
        'restaurantId',
        fallback: '',
      ),
      restaurantName: JsonHelpers.requireString(json, 'restaurantName'),
      vegetarian: JsonHelpers.requireBool(json, 'vegetarian', fallback: true),
      quantity: qty <= 0 ? 1 : qty,
      unitPrice: unit,
      total: total,
      currency: JsonHelpers.requireString(json, 'currency', fallback: 'INR'),
      status: JsonHelpers.requireString(
        json,
        'status',
        fallback: 'sandbox_confirmed',
      ),
      sandbox: JsonHelpers.requireBool(json, 'sandbox', fallback: true),
      latitude: JsonHelpers.optionalDouble(json, 'latitude'),
      longitude: JsonHelpers.optionalDouble(json, 'longitude'),
      createdAt: JsonHelpers.parseDateTime(json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'proposalId': proposalId,
      if (sessionId != null) 'sessionId': sessionId,
      if (runId != null) 'runId': runId,
      'itemId': itemId,
      'itemName': itemName,
      'restaurantId': restaurantId,
      'restaurantName': restaurantName,
      'vegetarian': vegetarian,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'total': total,
      'currency': currency,
      'status': status,
      'sandbox': sandbox,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }
}
