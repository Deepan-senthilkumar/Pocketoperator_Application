import '../../data/models/proposal_model.dart';

/// Typed application exception carrying backend error codes, retryability,
/// and optional stale proposal recovery details.
class AppException implements Exception {
  const AppException({
    required this.code,
    required this.message,
    this.statusCode,
    this.retryable = false,
    this.details,
    this.replacementProposal,
  });

  final String code;
  final String message;
  final int? statusCode;
  final bool retryable;
  final Map<String, dynamic>? details;
  final ProposalModel? replacementProposal;

  bool get isStaleProposal => code == 'STALE_PROPOSAL';

  bool get isNetworkError =>
      code == 'NETWORK_TIMEOUT' ||
      code == 'SERVER_UNAVAILABLE' ||
      code == 'CONNECTION_ERROR';

  @override
  String toString() => 'AppException($code, status=$statusCode): $message';
}
