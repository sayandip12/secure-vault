// ╔══════════════════════════════════════════════════════════════╗
// ║  SECURE VAULT — Firebase Options                            ║
// ║  ⚠️  REPLACE THESE VALUES with your real Firebase project   ║
// ║  Run: flutterfire configure --project=YOUR_PROJECT_ID       ║
// ╚══════════════════════════════════════════════════════════════╝
//
// HOW TO GET REAL VALUES:
// 1. Go to https://console.firebase.google.com
// 2. Create a project (or use existing)
// 3. Register Android app with package: com.securevault.app
// 4. Download google-services.json → place in android/app/
// 5. Run: dart pub global activate flutterfire_cli
//        flutterfire configure --project=YOUR_PROJECT_ID
// This file will be auto-generated with real values.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // ⚠️ REPLACE with your actual Firebase project values
  // Get from: Firebase Console → Project Settings → Your apps → Android
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'YOUR_ANDROID_API_KEY',
    appId: '1:YOUR_SENDER_ID:android:YOUR_APP_ID',
    messagingSenderId: 'YOUR_SENDER_ID',
    projectId: 'YOUR_PROJECT_ID',
    storageBucket: 'YOUR_PROJECT_ID.firebasestorage.app',
  );

  // ⚠️ REPLACE with your actual Firebase iOS values (if targeting iOS)
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'YOUR_IOS_API_KEY',
    appId: '1:YOUR_SENDER_ID:ios:YOUR_APP_ID',
    messagingSenderId: 'YOUR_SENDER_ID',
    projectId: 'YOUR_PROJECT_ID',
    storageBucket: 'YOUR_PROJECT_ID.firebasestorage.app',
    iosClientId: 'YOUR_IOS_CLIENT_ID',
    iosBundleId: 'com.securevault.app',
  );
}
