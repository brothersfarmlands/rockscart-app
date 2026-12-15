import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_options.dart';

/// "Continue with Google": Google account → Firebase → a Firebase ID token the RocksCart API accepts.
class GoogleAuth {
  static Future<void>? _ready;

  static bool get available => RocksCartFirebase.currentPlatform != null;

  /// Starts Firebase early on the website, so the Google pop-up opens straight from the tap
  /// (browsers block pop-ups that open after a delay).
  static void warmUp() {
    if (kIsWeb && available) _init().catchError((_) {});
  }

  static Future<void> _init() => _ready ??= () async {
        if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: RocksCartFirebase.currentPlatform);
        if (kIsWeb) return; // The website uses Firebase's own Google pop-up.
        await GoogleSignIn.instance.initialize(
          clientId: defaultTargetPlatform == TargetPlatform.iOS ? RocksCartFirebase.iosClientId : null,
          serverClientId: RocksCartFirebase.webClientId,
        );
      }();

  /// Returns the Firebase ID token, or null if the person closed the Google account picker.
  static Future<String?> signIn() async {
    await _init();
    if (kIsWeb) return _signInOnWeb();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      rethrow;
    }
    final googleToken = account.authentication.idToken;
    if (googleToken == null) throw StateError('Google did not return a sign-in token.');
    final result = await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: googleToken));
    return result.user?.getIdToken();
  }

  /// Website: Google's account chooser opens in a pop-up window.
  static Future<String?> _signInOnWeb() async {
    try {
      final result = await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
      return await result.user?.getIdToken();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request' || e.code == 'user-cancelled') return null;
      rethrow;
    }
  }

  /// Forgets the Google account on this phone so the picker shows again next time.
  static Future<void> signOut() async {
    if (!available || _ready == null) return;
    try {
      await _ready;
      await FirebaseAuth.instance.signOut();
      if (!kIsWeb) await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Signing out of RocksCart matters more than Google's own session.
    }
  }
}
