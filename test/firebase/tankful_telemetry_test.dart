import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/firebase/tankful_telemetry.dart';

void main() {
  test('logEvent is a no-op when Firebase is not bootstrapped', () async {
    // Pure unit tests never start Firebase; the facade must not throw.
    await TankfulTelemetry.logEvent(
      'ads_reward_earned',
      params: {
        'platform': 'android',
        'outcome': 'earned',
        'email': 'should-be-stripped@example.com',
        'odometer': 12345,
      },
    );
    await TankfulTelemetry.adsGateShown(platform: 'ios');
    await TankfulTelemetry.backupSignInSuccess(platform: 'android');
    await TankfulTelemetry.recordError(StateError('x'), StackTrace.current);
  });
}
