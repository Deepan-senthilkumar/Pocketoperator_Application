/// Environment configuration supplied via `--dart-define`.
///
/// Defaults to live Node.js + Gemini backend (`USE_MOCK_API=false`) targeting
/// `http://127.0.0.1:3000` (works on physical devices with `adb reverse tcp:3000 tcp:3000`
/// and desktop/web; pass `--dart-define=API_BASE_URL=http://10.0.2.2:3000` for Android Emulator).
class AppConfig {
  AppConfig._();

  static const bool useMockApi = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  static const bool hasCustomBaseUrl = bool.hasEnvironment('API_BASE_URL');

  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:3000',
  );

  static const int requestTimeoutSeconds = int.fromEnvironment(
    'REQUEST_TIMEOUT_SECONDS',
    defaultValue: 20,
  );

  /// Normalized API base URL without trailing slash.
  static String get apiBaseUrl {
    final trimmed = _rawBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Duration get requestTimeout =>
      const Duration(seconds: requestTimeoutSeconds);
}
