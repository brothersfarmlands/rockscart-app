import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';

/// Order updates as phone notifications (Firebase Cloud Messaging). Android only for now:
/// the backend accepts android and ios devices, and iOS is not registered with Firebase yet.
class Push {
  static bool get available => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String? _token;
  static StreamSubscription<String>? _refresh;
  static StreamSubscription<RemoteMessage>? _foreground;
  static StreamSubscription<RemoteMessage>? _opened;

  /// Asks for permission once, then sends this phone's token to the API with [save].
  /// [onMessage] runs when a notification arrives while the app is open.
  static Future<void> register(Future<void> Function(String token) save, {void Function(RemoteMessage m)? onMessage, void Function(RemoteMessage m)? onOpen}) async {
    if (!available) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: RocksCartFirebase.currentPlatform);
      final m = FirebaseMessaging.instance;
      final perm = await m.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await m.getToken();
      if (token == null) return;
      if (token != _token) {
        await save(token);
        _token = token;
      }
      _refresh ??= m.onTokenRefresh.listen((t) async {
        _token = t;
        await save(t).catchError((_) {});
      });
      if (onOpen != null) {
        _opened ??= FirebaseMessaging.onMessageOpenedApp.listen(onOpen);
        final first = await m.getInitialMessage();
        if (first != null) onOpen(first);
      }
      if (onMessage != null) {
        await _foreground?.cancel();
        _foreground = FirebaseMessaging.onMessage.listen(onMessage);
      }
    } catch (e) {
      debugPrint('Push setup skipped: $e');
    }
  }

  /// The token to remove from the account when signing out, if this phone registered one.
  static String? takeToken() {
    final t = _token;
    _token = null;
    return t;
  }
}
