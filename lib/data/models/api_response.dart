import '../../core/errors/app_exception.dart';
import 'api_error_model.dart';
import 'json_helpers.dart';
import 'proposal_model.dart';

/// Standard API envelope `{ "success": bool, "data": ..., "error": ... }`.
class ApiResponse<T> {
  const ApiResponse({required this.success, this.data, this.error});

  final bool success;
  final T? data;
  final ApiErrorModel? error;

  static T unwrap<T>(
    Object? rawBody,
    T Function(Object? data) parser, {
    int? statusCode,
  }) {
    final map = JsonHelpers.asMap(rawBody, field: 'response');
    final success = JsonHelpers.requireBool(map, 'success', fallback: false);
    if (!success) {
      final errorMap = JsonHelpers.asNullableMap(map['error']);
      final apiError = errorMap != null
          ? ApiErrorModel.fromJson(errorMap)
          : const ApiErrorModel(
              code: 'API_ERROR',
              message: 'The server returned an error response.',
            );

      ProposalModel? replacement;
      final replacementRaw =
          apiError.details?['replacementProposal'] ??
          JsonHelpers.asNullableMap(map['data'])?['replacementProposal'];
      final replacementMap = JsonHelpers.asNullableMap(replacementRaw);
      if (replacementMap != null) {
        replacement = ProposalModel.fromJson(replacementMap);
      }

      throw AppException(
        code: apiError.code,
        message: apiError.message,
        statusCode: statusCode,
        retryable: apiError.retryable,
        details: apiError.details,
        replacementProposal: replacement,
      );
    }

    return parser(map['data']);
  }
}
