import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traccar_client_sdk/traccar_client_sdk.dart';
import 'package:traccar_manager/app_defaults.dart';
import 'package:traccar_manager/tracking/tracking_service.dart';
import 'package:traccar_manager/tracking/tracking_settings.dart';

class FakePreferences implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSdk implements TraccarClientSdk {
  final calls = <String>[];
  Config? applied;
  bool failUpdate = false;

  @override
  Future<void> init(Config config) async => calls.add('init');

  @override
  Future<void> setConfig(Config config) async {
    calls.add('setConfig');
    if (failUpdate) throw StateError('SDK update failed');
    applied = config;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('saved settings are restored and applied to the SDK', () async {
    final preferences = FakePreferences();
    final sdk = FakeSdk();
    final service = TrackingService(preferences: preferences, tracker: sdk);
    const settings = TrackingSettings(
      serverUrl: 'https://tracker.example:5055',
      deviceId: 'phone-123',
      accuracy: Accuracy.high,
      distanceMeters: 20,
      intervalSeconds: 30,
      angleDegrees: 15,
      heartbeatIntervalSeconds: 120,
      buffer: false,
      wakeLock: true,
      preferPlatformProviders: true,
      stopDetection: false,
    );

    await service.saveSettings(settings);
    final restored =
        await TrackingService(
          preferences: preferences,
          tracker: sdk,
        ).loadSettings();

    expect(sdk.calls, ['init', 'setConfig']);
    expect(sdk.applied!.serverUrl, settings.serverUrl);
    expect(sdk.applied!.deviceId, settings.deviceId);
    expect(sdk.applied!.location.accuracy, Accuracy.high);
    expect(sdk.applied!.location.intervalSeconds, 30);
    expect(sdk.applied!.location.heartbeatIntervalSeconds, 120);
    expect(sdk.applied!.wakeLock, isTrue);
    expect(sdk.applied!.preferPlatformProviders, isTrue);
    expect(restored.encode(), settings.encode());
  });

  test(
    'first-use defaults match the game setup without starting tracking',
    () async {
      final sdk = FakeSdk();
      final service = TrackingService(
        preferences: FakePreferences(),
        tracker: sdk,
      );
      final settings = await service.loadSettings();
      final config = settings.toSdkConfig();

      expect(AppDefaults.managerUrlFor(null), 'https://www.trkd-game.de');
      expect(
        AppDefaults.managerUrlFor('https://saved.example/'),
        'https://saved.example',
      );
      expect(config.serverUrl, 'http://www.trkd-game.de:5055/');
      expect(config.deviceId, isEmpty);
      expect(config.location.accuracy, Accuracy.highest);
      expect(config.location.distanceMeters, 10);
      expect(config.location.intervalSeconds, 30);
      expect(config.location.angleDegrees, 30);
      expect(config.location.heartbeatIntervalSeconds, 60);
      expect(config.location.stopDetection, isFalse);
      expect(config.buffer, isTrue);
      expect(config.wakeLock, isTrue);
      expect(config.preferPlatformProviders, isFalse);
      expect(sdk.calls, isEmpty);
    },
  );

  test('previous settings retain their values and old SDK defaults', () async {
    final preferences =
        FakePreferences()
          ..values['phone_tracking_settings'] = jsonEncode({
            'serverUrl': 'https://saved.example',
            'deviceId': 'existing-phone',
            'accuracy': 'medium',
            'distanceMeters': 75,
            'intervalSeconds': 300,
            'angleDegrees': 0,
            'buffer': false,
            'stopDetection': true,
          });
    final sdk = FakeSdk();
    final service = TrackingService(preferences: preferences, tracker: sdk);

    final settings = await service.loadSettings();
    expect(settings.serverUrl, 'https://saved.example');
    expect(settings.deviceId, 'existing-phone');
    expect(settings.accuracy, Accuracy.medium);
    expect(settings.distanceMeters, 75);
    expect(settings.intervalSeconds, 300);
    expect(settings.angleDegrees, 0);
    expect(settings.buffer, isFalse);
    expect(settings.stopDetection, isTrue);
    expect(settings.heartbeatIntervalSeconds, 0);
    expect(settings.wakeLock, isFalse);
    expect(sdk.calls, isEmpty);
  });

  test('setup links prefill recommended tracking settings', () {
    final settings = TrackingSettings.fromSetupUri(
      Uri.parse(
        'org.traccar.client://setup?url=https%3A%2F%2Ftracker.example%3A5055%2F'
        '&id=phone-123&accuracy=highest&distance=10&interval=30&angle=30'
        '&heartbeat=60&buffer=true&wakelock=true&stop_detection=false'
        '&prefer_platform_providers=true',
      ),
    );

    expect(settings.serverUrl, 'https://tracker.example:5055/');
    expect(settings.deviceId, 'phone-123');
    expect(settings.accuracy, Accuracy.highest);
    expect(settings.distanceMeters, 10);
    expect(settings.intervalSeconds, 30);
    expect(settings.angleDegrees, 30);
    expect(settings.heartbeatIntervalSeconds, 60);
    expect(settings.buffer, isTrue);
    expect(settings.wakeLock, isTrue);
    expect(settings.stopDetection, isFalse);
    expect(settings.preferPlatformProviders, isTrue);
  });

  test('SDK update failure does not replace saved settings', () async {
    final preferences = FakePreferences();
    final sdk = FakeSdk();
    final service = TrackingService(preferences: preferences, tracker: sdk);
    const previous = TrackingSettings(
      serverUrl: 'https://old.example',
      deviceId: 'old',
    );
    await service.saveSettings(previous);
    sdk.failUpdate = true;

    await expectLater(
      service.saveSettings(
        const TrackingSettings(
          serverUrl: 'https://new.example',
          deviceId: 'new',
        ),
      ),
      throwsStateError,
    );
    expect((await service.loadSettings()).encode(), previous.encode());
  });
}
