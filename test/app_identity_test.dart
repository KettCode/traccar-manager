import 'package:flutter_test/flutter_test.dart';
import 'package:traccar_manager/app_identity.dart';

void main() {
  test('login redirects use the platform-specific app scheme', () {
    expect(AppIdentity.linkScheme(isAndroid: true), 'de.trkdgame.app');
    expect(AppIdentity.linkScheme(isAndroid: false), 'org.traccar.manager');
    expect(AppIdentity.traccarClientSetupScheme, 'org.traccar.client');
    expect(AppIdentity.notificationApplication(isAndroid: true), 'trkd');
    expect(AppIdentity.notificationApplication(isAndroid: false), 'traccar');
  });
}
