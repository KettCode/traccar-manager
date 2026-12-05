/// Platform-specific identifiers for the app's custom login redirects.
abstract final class AppIdentity {
  static const androidApplicationId = 'de.trkdgame.app';
  static const traccarClientSetupScheme = 'org.traccar.client';
  static const iosLinkScheme = 'org.traccar.manager';

  static String linkScheme({required bool isAndroid}) =>
      isAndroid ? androidApplicationId : iosLinkScheme;

  static String notificationApplication({required bool isAndroid}) =>
      isAndroid ? 'trkd' : 'traccar';
}
