import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'router.dart';
import 'store.dart';
import 'theme.dart';

/// Key for showing short messages ("toasts") from anywhere.
final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Short message at the bottom of the screen, with an optional action.
void toast(String message, {String? actionLabel, VoidCallback? onAction}) {
  final messenger = messengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      // Sits above the bottom navigation and action bars.
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      dismissDirection: DismissDirection.horizontal,
      duration: Duration(milliseconds: actionLabel == null ? 1800 : 3500),
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ));
}

class RocksCartApp extends StatelessWidget {
  RocksCartApp({super.key, required this.store, this.initialRoute = '/'}) {
    store.onError ??= toast;
    store.onPush ??= (title, body) => toast(body == null ? title : '$title: $body',
        actionLabel: 'View', onAction: () => navigatorKey.currentState?.pushNamed('/notifications'));
    store.onPushOpened ??= (orderId) =>
        navigatorKey.currentState?.pushNamed(orderId == null ? '/notifications' : '/track/$orderId');
    store.onSignedOut ??= () {
      toast('Your session has ended. Please sign in again.');
      navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
    };
  }
  final Store store;
  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<Store>.value(
      value: store,
      child: Consumer<Store>(
        builder: (context, s, _) => MaterialApp(
          title: 'RocksCart',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messengerKey,
          navigatorKey: navigatorKey,
          theme: buildTheme(RcColors.light, Brightness.light),
          darkTheme: buildTheme(RcColors.dark, Brightness.dark),
          themeMode: s.themeMode,
          initialRoute: initialRoute,
          onGenerateRoute: onGenerateRoute,
          // Let mouse users drag sideways lists (categories, offers) on the website.
          scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          onGenerateInitialRoutes: (name) => [onGenerateRoute(RouteSettings(name: name))],
          // Keep layouts stable when the phone's font size is set very large.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
