import '../../core/errors/app_exception.dart';

/// Defensive JSON parsing helpers shared across all API models.
class JsonHelpers {
  JsonHelpers._();

  static Map<String, dynamic> asMap(Object? value, {String field = 'root'}) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw AppException(
      code: 'INVALID_RESPONSE',
      message: 'Expected an object for "$field".',
    );
  }

  static Map<String, dynamic>? asNullableMap(Object? value) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return null;
  }

  static List<dynamic> asList(Object? value, {String field = 'items'}) {
    if (value is List) return value;
    throw AppException(
      code: 'INVALID_RESPONSE',
      message: 'Expected a list for "$field".',
    );
  }

  static String requireString(
    Map<String, dynamic> json,
    String key, {
    String? fallback,
  }) {
    final raw = json[key];
    if (raw is String && raw.trim().isNotEmpty) {
      return raw.trim();
    }
    if (raw != null && raw is! Map && raw is! List) {
      final s = raw.toString().trim();
      if (s.isNotEmpty) return s;
    }
    if (fallback != null) return fallback;
    throw AppException(
      code: 'INVALID_RESPONSE',
      message: 'Missing required string field "$key".',
    );
  }

  static String? optionalString(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }

  static bool requireBool(
    Map<String, dynamic> json,
    String key, {
    bool? fallback,
  }) {
    final raw = json[key];
    if (raw is bool) return raw;
    if (raw is String) {
      if (raw.toLowerCase() == 'true') return true;
      if (raw.toLowerCase() == 'false') return false;
    }
    if (fallback != null) return fallback;
    throw AppException(
      code: 'INVALID_RESPONSE',
      message: 'Missing required boolean field "$key".',
    );
  }

  static num requireNum(
    Map<String, dynamic> json,
    String key, {
    num? fallback,
  }) {
    final raw = json[key];
    if (raw is num && raw.isFinite) return raw;
    if (raw is String) {
      final parsed = num.tryParse(raw.trim());
      if (parsed != null && parsed.isFinite) return parsed;
    }
    if (fallback != null) return fallback;
    throw AppException(
      code: 'INVALID_RESPONSE',
      message: 'Missing required numeric field "$key".',
    );
  }

  static double? optionalDouble(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is num) {
      final d = raw.toDouble();
      return d.isFinite ? d : null;
    }
    if (raw is String) {
      final d = double.tryParse(raw.trim());
      return (d != null && d.isFinite) ? d : null;
    }
    return null;
  }

  static DateTime parseDateTime(Object? raw, {DateTime? fallback}) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed;
    }
    return fallback ?? DateTime.now().toUtc();
  }

  static String formatPrice(num amount, {String currency = 'INR'}) {
    final symbol = currency.toUpperCase() == 'INR' ? '₹' : '$currency ';
    if (amount == amount.roundToDouble()) {
      return '$symbol${amount.toInt()}';
    }
    return '$symbol${amount.toStringAsFixed(2)}';
  }
}
