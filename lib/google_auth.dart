import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_options.dart';

/// "Continue with Google": Google account → Firebase → a Firebase ID token the RocksCart API accepts.
class GoogleAuth {
  static Future<void>? _ready;

  static bool get available => RocksCartFirebase.currentPlatform != null;

  static Future<void> _init() => _ready ??= () async {
        if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: RocksCartFirebase.currentPlatform);
        await GoogleSignIn.instance.initialize(serverClientId: RocksCartFirebase.webClientId);
      }();

  /// Returns the Firebase ID token, or null if the person closed the Google account picker.
  static Future<String?> signIn() async {
    await _init();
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

  /// Forgets the Google account on this phone so the picker shows again next time.
  static Future<void> signOut() async {
    if (!available || _ready == null) return;
    try {
      await _ready;
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Signing out of RocksCart matters more than Google's own session.
    }
  }
}
