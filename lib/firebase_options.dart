import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'PLACE_YOUR_FIREBASE_API_KEY',
    authDomain: 'PLACE_YOUR_FIREBASE_AUTH_DOMAIN',
    databaseURL: 'PLACE_YOUR_FIREBASE_DATABASE_URL',
    projectId: 'PLACE_YOUR_PROJECT_ID',
    storageBucket: 'PLACE_YOUR_STORAGE_BUCKET',
    messagingSenderId: 'PLACE_YOUR_SENDER_ID',
    appId: 'PLACE_YOUR_APP_ID',
    measurementId: 'PLACE_YOUR_MEASUREMENT_ID',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'PLACE_YOUR_API_KEY',
    authDomain: 'PLACE_YOUR_FIREBASE_AUTH_DOMAIN',
    databaseURL: 'PLACE_YOUR_FIREBASE_DATABASE_URL',
    projectId: 'PLACE_YOUR_PROJECT_ID',
    storageBucket: 'PLACE_YOUR_STORAGE_BUCKET',
    messagingSenderId: 'PLACE_YOUR_SENDER_ID',
    appId: 'PLACE_YOUR_APP_ID',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'PLACE_YOUR_FIREBASE_API_KEY',
    appId: 'PLACE_YOUR_APP_ID',
    messagingSenderId: 'PLACE_YOUR_SENDER_ID',
    projectId: 'PLACE_YOUR_PROJECT_ID',
    storageBucket: 'PLACE_YOUR_STORAGE_BUCKET',
    iosBundleId: 'com.example.customer',
    databaseURL: 'PLACE_YOUR_FIREBASE_DATABASE_URL',
  );
}
