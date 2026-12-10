// Firebase config for project "malay-arab-house" (written by hand from the
// Firebase console, same content `flutterfire configure` would generate).
// These values are public identifiers, not secrets; the security rules protect the data.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      _ => throw UnsupportedError(
          'Only Android is set up. Register an iOS app in the Firebase console to add iPhone.',
        ),
    };
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyC_uizkOVbhny0ul7OKHfsKTKBFDI6r6Bg',
    appId: '1:893597407456:android:35e1d523ead0e103a0d885',
    messagingSenderId: '893597407456',
    projectId: 'malay-arab-house',
    storageBucket: 'malay-arab-house.firebasestorage.app',
  );

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyC_uizkOVbhny0ul7OKHfsKTKBFDI6r6Bg',
    appId: '1:893597407456:web:6f5299326e0ef601a0d885',
    messagingSenderId: '893597407456',
    projectId: 'malay-arab-house',
    authDomain: 'malay-arab-house.firebaseapp.com',
    storageBucket: 'malay-arab-house.firebasestorage.app',
  );
}
