import 'dart:convert';

import 'package:traccar_client_sdk/traccar_client_sdk.dart';
import 'package:traccar_manager/app_defaults.dart';

class TrackingSettings {
  const TrackingSettings({
    this.serverUrl = AppDefaults.trackingUrl,
    this.deviceId = '',
    this.accuracy = AppDefaults.trackingAccuracy,
    this.distanceMeters = AppDefaults.trackingDistanceMeters,
    this.intervalSeconds = AppDefaults.trackingIntervalSeconds,
    this.angleDegrees = AppDefaults.trackingAngleDegrees,
    this.heartbeatIntervalSeconds = AppDefaults.trackingHeartbeatSeconds,
    this.buffer = AppDefaults.trackingBuffer,
    this.wakeLock = AppDefaults.trackingWakeLock,
    this.preferPlatformProviders = false,
    this.stopDetection = AppDefaults.trackingStopDetection,
  });

  final String serverUrl;
  final String deviceId;
  final Accuracy accuracy;
  final int distanceMeters;
  final int intervalSeconds;
  final int angleDegrees;
  final int heartbeatIntervalSeconds;
  final bool buffer;
  final bool wakeLock;
  final bool preferPlatformProviders;
  final bool stopDetection;

  Config toSdkConfig() => Config(
    serverUrl: serverUrl,
    deviceId: deviceId,
    location: LocationConfig(
      accuracy: accuracy,
      distanceMeters: distanceMeters,
      intervalSeconds: intervalSeconds,
      angleDegrees: angleDegrees,
      heartbeatIntervalSeconds: heartbeatIntervalSeconds,
      stopDetection: stopDetection,
    ),
    buffer: buffer,
    wakeLock: wakeLock,
    preferPlatformProviders: preferPlatformProviders,
  );

  String encode() => jsonEncode({
    'serverUrl': serverUrl,
    'deviceId': deviceId,
    'accuracy': accuracy.name,
    'distanceMeters': distanceMeters,
    'intervalSeconds': intervalSeconds,
    'angleDegrees': angleDegrees,
    'heartbeatIntervalSeconds': heartbeatIntervalSeconds,
    'buffer': buffer,
    'wakeLock': wakeLock,
    'preferPlatformProviders': preferPlatformProviders,
    'stopDetection': stopDetection,
  });

  factory TrackingSettings.fromSetupUri(Uri uri) {
    const defaults = TrackingSettings();
    final parameters = uri.queryParameters;
    return TrackingSettings(
      serverUrl: parameters['url'] ?? defaults.serverUrl,
      deviceId: parameters['id'] ?? defaults.deviceId,
      accuracy:
          Accuracy.values
              .where((value) => value.name == parameters['accuracy'])
              .firstOrNull ??
          defaults.accuracy,
      distanceMeters:
          int.tryParse(parameters['distance'] ?? '') ?? defaults.distanceMeters,
      intervalSeconds:
          int.tryParse(parameters['interval'] ?? '') ??
          defaults.intervalSeconds,
      angleDegrees:
          int.tryParse(parameters['angle'] ?? '') ?? defaults.angleDegrees,
      heartbeatIntervalSeconds:
          int.tryParse(parameters['heartbeat'] ?? '') ??
          defaults.heartbeatIntervalSeconds,
      buffer: _parseBoolean(parameters['buffer'], defaults.buffer),
      wakeLock: _parseBoolean(parameters['wakelock'], defaults.wakeLock),
      preferPlatformProviders: _parseBoolean(
        parameters['prefer_platform_providers'],
        defaults.preferPlatformProviders,
      ),
      stopDetection: _parseBoolean(
        parameters['stop_detection'],
        defaults.stopDetection,
      ),
    );
  }

  factory TrackingSettings.decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    return TrackingSettings(
      serverUrl: json['serverUrl'] as String? ?? '',
      deviceId: json['deviceId'] as String? ?? '',
      accuracy:
          Accuracy.values
              .where((value) => value.name == json['accuracy'])
              .firstOrNull ??
          Accuracy.medium,
      distanceMeters: json['distanceMeters'] as int? ?? 75,
      intervalSeconds: json['intervalSeconds'] as int? ?? 300,
      angleDegrees: json['angleDegrees'] as int? ?? 0,
      // Older saved settings used the SDK defaults for these options.
      heartbeatIntervalSeconds: json['heartbeatIntervalSeconds'] as int? ?? 0,
      buffer: json['buffer'] as bool? ?? true,
      wakeLock: json['wakeLock'] as bool? ?? false,
      preferPlatformProviders:
          json['preferPlatformProviders'] as bool? ?? false,
      stopDetection: json['stopDetection'] as bool? ?? true,
    );
  }
}

bool _parseBoolean(String? value, bool defaultValue) {
  switch (value?.toLowerCase()) {
    case 'true':
      return true;
    case 'false':
      return false;
    default:
      return defaultValue;
  }
}
