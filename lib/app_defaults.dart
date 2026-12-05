import 'package:traccar_client_sdk/traccar_client_sdk.dart';

/// First-use values. Saved user settings always take precedence.
abstract final class AppDefaults {
  static const managerUrl = 'https://www.trkd-game.de';
  static const trackingUrl = 'http://www.trkd-game.de:5055/';

  static const trackingAccuracy = Accuracy.highest;
  static const trackingDistanceMeters = 10;
  static const trackingIntervalSeconds = 30;
  static const trackingAngleDegrees = 30;
  static const trackingHeartbeatSeconds = 60;
  static const trackingBuffer = true;
  static const trackingWakeLock = true;
  static const trackingStopDetection = false;

  static String managerUrlFor(String? savedUrl) {
    final url = savedUrl ?? managerUrl;
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }
}
