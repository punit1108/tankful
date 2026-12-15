import 'package:flutter_test/flutter_test.dart';
import 'package:tankful/data/firebase/firebase_google_backup_auth.dart';
import 'package:tankful/sync/backup_auth.dart';

void main() {
  test('createForBootstrap falls back to GoogleBackupAuth without Firebase', () {
    final auth = FirebaseGoogleBackupAuth.createForBootstrap(
      firebaseConfigured: false,
    );
    expect(auth, isA<GoogleBackupAuth>());
    expect(auth, isNot(isA<FirebaseGoogleBackupAuth>()));
  });
}
