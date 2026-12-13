// Firebase settings for the RocksCart project. These identify the app to Firebase and are not secrets.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class RocksCartFirebase {
  /// Web OAuth client of the Firebase project: Google sign-in on Android asks for an ID token for it.
  static const webClientId = '632711472302-7t11tkvak8a0v6mcsl4htlrmcul81oo6.apps.googleusercontent.com';

  /// Null where the app is not registered with Firebase yet (iOS).
  static FirebaseOptions? get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      _ => null,
    };
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyDMnBPflJwwD4ekTBzJhl3sxWUq_lXvznw',
    appId: '1:632711472302:android:da10644dd0eaeb507ef93f',
    messagingSenderId: '632711472302',
    projectId: 'rockscart',
    storageBucket: 'rockscart.firebasestorage.app',
  );

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyAUfcNfo0deJyk04OpiwsQMchjj7dHimXA',
    appId: '1:632711472302:web:6388e9e5dc3566ab7ef93f',
    messagingSenderId: '632711472302',
    projectId: 'rockscart',
    authDomain: 'rockscart.firebaseapp.com',
    storageBucket: 'rockscart.firebasestorage.app',
    measurementId: 'G-8XVE5BQZY7',
  );
}
