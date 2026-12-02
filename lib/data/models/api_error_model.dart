import 'json_helpers.dart';

/// Standard backend error payload returned when `success` is false.
class ApiErrorModel {
  const ApiErrorModel({
    required this.code,
    required this.message,
    this.retryable = false,
    this.details,
  });

  final String code;
  final String message;
  final bool retryable;
  final Map<String, dynamic>? details;

  factory ApiErrorModel.fromJson(Map<String, dynamic> json) {
    return ApiErrorModel(
      code: JsonHelpers.requireString(json, 'code', fallback: 'UNKNOWN_ERROR'),
      message: JsonHelpers.requireString(
        json,
        'message',
        fallback: 'An unexpected server error occurred.',
      ),
      retryable: JsonHelpers.requireBool(json, 'retryable', fallback: false),
      details: JsonHelpers.asNullableMap(json['details']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'message': message,
      'retryable': retryable,
      if (details != null) 'details': details,
    };
  }
}
