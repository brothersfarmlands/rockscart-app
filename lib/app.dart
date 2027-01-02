import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'catalogue.dart';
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
          // Reloading the website on an inner page still has to load the shop and sign back in first.
          onGenerateInitialRoutes: (name) => [
            if (Catalogue.isLoaded) onGenerateRoute(RouteSettings(name: name)) else splashRoute(next: name),
          ],
          // Keep layouts stable when the phone's font size is set very large.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15),
            ),
            child: _LivePing(store: store, child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

/// Reports once a minute, while the app is on screen, that this customer is in the shop.
class _LivePing extends StatefulWidget {
  const _LivePing({required this.store, required this.child});
  final Store store;
  final Widget child;

  @override
  State<_LivePing> createState() => _LivePingState();
}

class _LivePingState extends State<_LivePing> with WidgetsBindingObserver {
  bool _visible = true;
  late final Timer _timer = Timer.periodic(const Duration(minutes: 1), (_) {
    if (_visible) unawaited(widget.store.pingLive());
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (visible && !_visible) {
      unawaited(widget.store.pingLive());
      unawaited(widget.store.reloadCatalogue()); // prices and stock may have changed meanwhile
    }
    _visible = visible;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
