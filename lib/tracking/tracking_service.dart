import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_client_sdk/traccar_client_sdk.dart';
import 'package:traccar_manager/tracking/tracking_settings.dart';

abstract interface class TrackingController {
  Future<TrackingSettings> loadSettings();
  Future<void> saveSettings(TrackingSettings settings);
  Future<bool> isTracking();
  Future<void> start();
  Future<void> stop();
}

class TrackingService implements TrackingController {
  TrackingService({
    SharedPreferencesAsync? preferences,
    TraccarClientSdk? tracker,
  }) : _preferences = preferences ?? SharedPreferencesAsync(),
       _tracker = tracker ?? TraccarClientSdk();

  static const _settingsKey = 'phone_tracking_settings';
  final SharedPreferencesAsync _preferences;
  final TraccarClientSdk _tracker;

  @override
  Future<TrackingSettings> loadSettings() async {
    final stored = await _preferences.getString(_settingsKey);
    return stored == null
        ? const TrackingSettings()
        : TrackingSettings.decode(stored);
  }

  @override
  Future<void> saveSettings(TrackingSettings settings) async {
    final previous = await _preferences.getString(_settingsKey);
    final config = settings.toSdkConfig();
    // init is idempotent and does not update a previously configured tracker.
    await _tracker.init(config);
    await _tracker.setConfig(config);
    try {
      await _preferences.setString(_settingsKey, settings.encode());
    } catch (_) {
      if (previous != null) {
        try {
          await _tracker.setConfig(
            TrackingSettings.decode(previous).toSdkConfig(),
          );
        } catch (_) {
          // Preserve the original storage error for the caller.
        }
      }
      rethrow;
    }
  }

  @override
  Future<bool> isTracking() => _tracker.isTracking();
  @override
  Future<void> start() => _tracker.start();
  @override
  Future<void> stop() => _tracker.stop();
}
