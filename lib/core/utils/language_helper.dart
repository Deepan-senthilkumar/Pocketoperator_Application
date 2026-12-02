enum AppLanguage { en, ta, tanglish }

/// Lightweight deterministic language helper for English, Tamil, and Tanglish
/// conversational fallback/status messages (no external translation API).
class LanguageHelper {
  LanguageHelper._();

  static final RegExp _tamilScript = RegExp(r'[\u0B80-\u0BFF]');
  static final RegExp _tanglishWords = RegExp(
    r'\b(sapadu|saiva|asaiva|unavu|venum|vena|kulla|kula|rooba|ruba|pannu|pannunga|seri|kaatu|kaatunga|vazhi|enaku|enakku|unga|ungal|illa|iruku|irukku|irukka|enna|vera|podhu|epdi|evlo|eppadi|kidaichirukku|kidaikuma|parunga|kandippa|illaama|nalla|saapadu|thanga|sollunga|venuma)\b',
    caseSensitive: false,
  );

  static AppLanguage detect(
    String? text, {
    AppLanguage fallback = AppLanguage.en,
  }) {
    final trimmed = text?.trim() ?? '';
    if (trimmed.isEmpty) return fallback;
    if (_tamilScript.hasMatch(trimmed)) return AppLanguage.ta;
    if (_tanglishWords.hasMatch(trimmed)) return AppLanguage.tanglish;
    return AppLanguage.en;
  }

  static String orderConfirmedMessage(AppLanguage lang) {
    switch (lang) {
      case AppLanguage.ta:
        return 'உங்கள் சோதனை ஆர்டர் சேமிக்கப்பட்டது!';
      case AppLanguage.tanglish:
        return 'Unga sandbox order save aayiduchu!';
      case AppLanguage.en:
        return 'Your sandbox order is saved!';
    }
  }

  static String proposalCancelledMessage(AppLanguage lang) {
    switch (lang) {
      case AppLanguage.ta:
        return 'ஆர்டர் ரத்து செய்யப்பட்டது. எந்த ஆர்டரும் உருவாக்கப்படவில்லை. வேறு உணவு தேட வேண்டுமென்றால் சொல்லுங்கள்.';
      case AppLanguage.tanglish:
        return 'Proposal cancel aayiduchu. Endha order-um save aagala. Vera meal thedanum na sollunga.';
      case AppLanguage.en:
        return 'Proposal cancelled. No order was created. Let me know if you want to search for another meal.';
    }
  }

  static String genericChatErrorMessage(AppLanguage lang) {
    return 'Unable to process your request right now. Please try again.';
  }

  static String confirmVerifyRetryMessage(AppLanguage lang) {
    return 'Confirmation could not be verified. Tap Retry to safely check or re-confirm with the same idempotency key.';
  }

  static String cancelErrorMessage(AppLanguage lang) {
    return 'Could not cancel the proposal. Please try again.';
  }

  static String proposalProposalReadyMessage(
    AppLanguage lang, {
    required int total,
  }) {
    switch (lang) {
      case AppLanguage.ta:
        return '₹$total-க்கு குறைந்த விலையில் உணவு கிடைத்துள்ளது. கீழே உள்ள ஆர்டரை சரிபார்த்து உறுதிப்படுத்துங்கள்.';
      case AppLanguage.tanglish:
        return '₹$total-ku cheapest meal kidaichirukku. Order-ah check panni confirm pannunga.';
      case AppLanguage.en:
        return 'Found the cheapest option for you! Please review and confirm below.';
    }
  }

  /// Maps technical transport/provider error codes to clean user-facing messages
  /// without exposing internal IPs, URLs, ports, or raw upstream JSON payloads.
  static String friendlyErrorMessage(
    AppLanguage lang, {
    required String code,
    required String fallback,
  }) {
    switch (code) {
      case 'SERVER_UNAVAILABLE':
      case 'CONNECTION_ERROR':
        return 'Unable to connect right now. Please check your connection and try again.';
      case 'NETWORK_TIMEOUT':
      case 'LLM_TIMEOUT':
      case 'AGENT_TIMEOUT':
        return 'The request took too long. Please check your connection and try again.';
      case 'LLM_PROVIDER_ERROR':
      case 'LLM_CONFIG_ERROR':
      case 'HTTP_ERROR':
      case 'INTERNAL_ERROR':
      case 'UNEXPECTED_ERROR':
        return 'The assistant is temporarily unavailable. Please try again in a moment.';
      default:
        return fallback;
    }
  }
}
