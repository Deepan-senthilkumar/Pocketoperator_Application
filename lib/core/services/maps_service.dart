import 'package:url_launcher/url_launcher.dart';

import '../../data/models/device_action_model.dart';

/// Function signature matching [url_launcher]'s `launchUrl` for clean testing.
typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

/// Launches Android Maps intents or safe HTTPS fallback using validated
/// restaurant coordinates only. Never requires current-location permission
/// and never executes arbitrary URLs supplied by the LLM.
class MapsService {
  MapsService({ExternalUrlLauncher? urlLauncher})
    : _urlLauncher = urlLauncher ?? _defaultExternalLauncher;

  final ExternalUrlLauncher _urlLauncher;

  static Future<bool> _defaultExternalLauncher(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Validates coordinates strictly before constructing any URI.
  static bool areValidCoordinates(double? latitude, double? longitude) {
    if (latitude == null || longitude == null) return false;
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90.0 &&
        latitude <= 90.0 &&
        longitude >= -180.0 &&
        longitude <= 180.0;
  }

  /// Builds a deterministic Android `geo:` intent URI from validated coordinates.
  static Uri buildGeoUri({
    required double latitude,
    required double longitude,
    String? restaurantName,
  }) {
    final safeLabel = _sanitizeLabel(restaurantName ?? 'Restaurant');
    final coords = '$latitude,$longitude';
    final encodedQuery = Uri.encodeComponent('$coords($safeLabel)');
    return Uri.parse('geo:$coords?q=$encodedQuery');
  }

  /// Builds a deterministic safe HTTPS Google Maps directions fallback URI.
  static Uri buildHttpsFallbackUri({
    required double latitude,
    required double longitude,
  }) {
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$latitude,$longitude',
    });
  }

  static String _sanitizeLabel(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^\w\s()\-.,]'), '').trim();
    return cleaned.isEmpty ? 'Restaurant' : cleaned;
  }

  /// Attempts installed Maps handler first (`geo:`), then safe HTTPS browser
  /// fallback (`https://www.google.com/maps/dir/...`), returning a distinct
  /// [MapsLaunchResult] without throwing on missing handlers.
  Future<MapsLaunchResult> openDirections({
    required double? latitude,
    required double? longitude,
    String? restaurantName,
  }) async {
    if (!areValidCoordinates(latitude, longitude)) {
      return MapsLaunchResult(
        outcome: MapsHandoffOutcome.couldNotOpen,
        message: 'Could not open directions: invalid or missing coordinates.',
        restaurantName: restaurantName,
        latitude: latitude,
        longitude: longitude,
      );
    }

    final lat = latitude!;
    final lng = longitude!;
    final label = restaurantName ?? 'Restaurant';

    // 1. Try installed Android Maps app via geo: intent.
    final geoUri = buildGeoUri(
      latitude: lat,
      longitude: lng,
      restaurantName: label,
    );
    try {
      final launchedNative = await _urlLauncher(geoUri);
      if (launchedNative) {
        return MapsLaunchResult(
          outcome: MapsHandoffOutcome.mapsOpened,
          message:
              'Maps opened for $label ($lat, $lng). Note: launching Maps does not prove navigation has started.',
          restaurantName: label,
          latitude: lat,
          longitude: lng,
        );
      }
    } catch (_) {
      // Fall through to safe HTTPS fallback.
    }

    // 2. Fallback to safe HTTPS Google Maps URL in external browser.
    final httpsUri = buildHttpsFallbackUri(latitude: lat, longitude: lng);
    try {
      final launchedBrowser = await _urlLauncher(httpsUri);
      if (launchedBrowser) {
        return MapsLaunchResult(
          outcome: MapsHandoffOutcome.browserFallbackOpened,
          message:
              'No installed Maps handler found. Browser fallback opened for $label ($lat, $lng).',
          restaurantName: label,
          latitude: lat,
          longitude: lng,
        );
      }
    } catch (_) {
      // Handled below as couldNotOpen.
    }

    return MapsLaunchResult(
      outcome: MapsHandoffOutcome.couldNotOpen,
      message:
          'Could not open directions on this device. Destination coordinates: $lat, $lng.',
      restaurantName: label,
      latitude: lat,
      longitude: lng,
    );
  }
}
