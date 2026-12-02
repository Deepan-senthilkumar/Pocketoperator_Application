import 'json_helpers.dart';

/// Pending or resolved meal proposal prepared by the backend.
class ProposalModel {
  const ProposalModel({
    required this.id,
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
    required this.directionsRequested,
    this.latitude,
    this.longitude,
    this.runId,
    this.sessionId,
    this.description,
    this.createdAt,
    this.staleReason,
  });

  final String id;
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
  final bool directionsRequested;
  final double? latitude;
  final double? longitude;
  final String? runId;
  final String? sessionId;
  final String? description;
  final DateTime? createdAt;
  final String? staleReason;

  bool get isPending => status == 'pending';
  bool get isConfirmed => status == 'confirmed';
  bool get isCancelled => status == 'cancelled';
  bool get isStale => status == 'stale' || status == 'superseded';

  String get dietaryLabel => vegetarian ? 'Vegetarian' : 'Non-Vegetarian';
  String get formattedUnitPrice =>
      JsonHelpers.formatPrice(unitPrice, currency: currency);
  String get formattedTotal =>
      JsonHelpers.formatPrice(total, currency: currency);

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

  ProposalModel copyWith({
    String? status,
    bool? directionsRequested,
    String? staleReason,
    num? unitPrice,
    num? total,
  }) {
    return ProposalModel(
      id: id,
      itemId: itemId,
      itemName: itemName,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      vegetarian: vegetarian,
      quantity: quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      total: total ?? this.total,
      currency: currency,
      status: status ?? this.status,
      sandbox: sandbox,
      directionsRequested: directionsRequested ?? this.directionsRequested,
      latitude: latitude,
      longitude: longitude,
      runId: runId,
      sessionId: sessionId,
      description: description,
      createdAt: createdAt,
      staleReason: staleReason ?? this.staleReason,
    );
  }

  factory ProposalModel.fromJson(Map<String, dynamic> json) {
    final qty = JsonHelpers.requireNum(json, 'quantity', fallback: 1).toInt();
    final unit = JsonHelpers.requireNum(json, 'unitPrice');
    final total = JsonHelpers.requireNum(json, 'total', fallback: unit * qty);
    return ProposalModel(
      id: JsonHelpers.requireString(json, 'id'),
      itemId: JsonHelpers.requireString(json, 'itemId'),
      itemName: JsonHelpers.requireString(json, 'itemName'),
      restaurantId: JsonHelpers.requireString(json, 'restaurantId'),
      restaurantName: JsonHelpers.requireString(json, 'restaurantName'),
      vegetarian: JsonHelpers.requireBool(json, 'vegetarian'),
      quantity: qty <= 0 ? 1 : qty,
      unitPrice: unit,
      total: total,
      currency: JsonHelpers.requireString(json, 'currency', fallback: 'INR'),
      status: JsonHelpers.requireString(json, 'status', fallback: 'pending'),
      sandbox: JsonHelpers.requireBool(json, 'sandbox', fallback: true),
      directionsRequested: JsonHelpers.requireBool(
        json,
        'directionsRequested',
        fallback: false,
      ),
      latitude: JsonHelpers.optionalDouble(json, 'latitude'),
      longitude: JsonHelpers.optionalDouble(json, 'longitude'),
      runId: JsonHelpers.optionalString(json, 'runId'),
      sessionId: JsonHelpers.optionalString(json, 'sessionId'),
      description: JsonHelpers.optionalString(json, 'description'),
      createdAt: json['createdAt'] != null
          ? JsonHelpers.parseDateTime(json['createdAt'])
          : null,
      staleReason: JsonHelpers.optionalString(json, 'staleReason'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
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
      'directionsRequested': directionsRequested,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (runId != null) 'runId': runId,
      if (sessionId != null) 'sessionId': sessionId,
      if (description != null) 'description': description,
      if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
      if (staleReason != null) 'staleReason': staleReason,
    };
  }
}
