// Firebase settings for the RocksCart project. These identify the app to Firebase and are not secrets.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class RocksCartFirebase {
  /// Web OAuth client of the Firebase project: Google sign-in on Android asks for an ID token for it.
  static const webClientId = '632711472302-7t11tkvak8a0v6mcsl4htlrmcul81oo6.apps.googleusercontent.com';

  /// iOS OAuth client (Google sign-in on iPhone). Its reversed form is the URL scheme in ios/Runner/Info.plist.
  static const iosClientId = '632711472302-am1vvn9rt6j73n30hl3p70mdjstjnq3p.apps.googleusercontent.com';

  /// Null on platforms the app is not registered for in Firebase.
  static FirebaseOptions? get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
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

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyAc7H8o8i-8C-W4EfijCPOJcAqm1f0eiMI',
    appId: '1:632711472302:ios:cd12483c90c17d5b7ef93f',
    messagingSenderId: '632711472302',
    projectId: 'rockscart',
    storageBucket: 'rockscart.firebasestorage.app',
    iosClientId: iosClientId,
    iosBundleId: 'com.rockscart.rockscart',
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
