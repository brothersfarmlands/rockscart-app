import 'package:flutter/material.dart';

import 'app.dart';
import 'google_auth.dart';
import 'store.dart';

/// The splash screen loads the catalogue from the API and signs back in.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.hydrate();
  GoogleAuth.warmUp();
  runApp(RocksCartApp(store: store));
}
