import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/tracking/tracking_screen.dart';
import 'package:traccar_manager/tracking/tracking_service.dart';
import 'package:traccar_manager/tracking/tracking_settings.dart';

class FakeTrackingService implements TrackingController {
  TrackingSettings settings = const TrackingSettings();
  bool tracking = false;
  int starts = 0;
  int stops = 0;
  bool failSave = false;

  @override
  Future<TrackingSettings> loadSettings() async => settings;

  @override
  Future<void> saveSettings(TrackingSettings value) async {
    if (failSave) throw StateError('save failed');
    settings = value;
  }

  @override
  Future<bool> isTracking() async => tracking;

  @override
  Future<void> start() async {
    starts++;
    tracking = true;
  }

  @override
  Future<void> stop() async {
    stops++;
    tracking = false;
  }
}

void main() {
  testWidgets('requires URL and device ID before starting tracking', (
    tester,
  ) async {
    final service =
        FakeTrackingService()..settings = const TrackingSettings(serverUrl: '');
    await tester.pumpWidget(
      MaterialApp(home: TrackingScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();

    expect(service.starts, 0);
    expect(
      find.text('Enter a valid HTTP or HTTPS tracking URL.'),
      findsOneWidget,
    );
    expect(find.text('Enter a device ID.'), findsOneWidget);
  });

  testWidgets('prefills the tracking server and starts only when enabled', (
    tester,
  ) async {
    final service = FakeTrackingService();
    await tester.pumpWidget(
      MaterialApp(home: TrackingScreen(service: service)),
    );
    await tester.pumpAndSettle();

    final server = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Tracking server URL'),
    );
    final device = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Device ID'),
    );
    expect(server.controller!.text, 'http://www.trkd-game.de:5055/');
    expect(device.controller!.text, isEmpty);
    expect(service.starts, 0);
    expect(service.tracking, isFalse);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Device ID'),
      'phone-123',
    );
    tester.testTextInput.hide();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(service.starts, 1);
    expect(service.settings.heartbeatIntervalSeconds, 60);
    expect(service.settings.wakeLock, isTrue);
    expect(service.settings.stopDetection, isFalse);
  });

  testWidgets('rejects a heartbeat below the supported minimum', (
    tester,
  ) async {
    final service = FakeTrackingService();
    await tester.pumpWidget(
      MaterialApp(home: TrackingScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Device ID'),
      'phone-123',
    );
    tester.testTextInput.hide();
    await tester.ensureVisible(find.text('Advanced'));
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    final heartbeat = find.widgetWithText(
      TextFormField,
      'Stationary heartbeat (seconds)',
    );
    await tester.ensureVisible(heartbeat);
    await tester.enterText(heartbeat, '10');
    tester.testTextInput.hide();
    await tester.ensureVisible(find.text('Save settings'));
    await tester.tap(find.text('Save settings'));
    await tester.pumpAndSettle();

    expect(
      find.text('Use 0 to disable or at least 60 seconds.'),
      findsOneWidget,
    );
    expect(service.settings.heartbeatIntervalSeconds, 60);
  });

  testWidgets('saves configuration, starts, and can stop with invalid edits', (
    tester,
  ) async {
    final service = FakeTrackingService();
    await tester.pumpWidget(
      MaterialApp(home: TrackingScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tracking server URL'),
      'https://tracker.example:5055',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Device ID'),
      'phone-123',
    );
    tester.testTextInput.hide();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();

    expect(service.settings.serverUrl, 'https://tracker.example:5055');
    expect(service.settings.deviceId, 'phone-123');
    expect(service.starts, 1);
    expect(service.tracking, isTrue);

    await tester.enterText(find.widgetWithText(TextFormField, 'Device ID'), '');
    tester.testTextInput.hide();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(service.stops, 1);
    expect(service.tracking, isFalse);
  });

  testWidgets('does not start if saving configuration fails', (tester) async {
    final service = FakeTrackingService()..failSave = true;
    await tester.pumpWidget(
      MaterialApp(home: TrackingScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tracking server URL'),
      'https://tracker.example',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Device ID'),
      'phone-123',
    );
    tester.testTextInput.hide();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();

    expect(service.starts, 0);
    expect(service.tracking, isFalse);
    expect(find.textContaining('Unable to start tracking'), findsOneWidget);
  });
}
