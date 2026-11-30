import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';

/// The settings are applied on the Emulator by the automation test (the
/// app reopens offline from the cache); here, what they ask for (AD-2).
void main() {
  test('the Firestore cache is persistent, without a size limit, and shared '
      'by every web tab', () {
    expect(firestoreCacheSettings.persistenceEnabled, isTrue);
    expect(
      firestoreCacheSettings.cacheSizeBytes,
      Settings.CACHE_SIZE_UNLIMITED,
    );
    expect(
      firestoreCacheSettings.webPersistentTabManager,
      const WebPersistentMultipleTabManager(),
    );
  });
}
