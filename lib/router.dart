import 'package:flutter/material.dart';

import 'screens/about_screen.dart';
import 'screens/addresses_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/area_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/category_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/checkout_screen.dart';
import 'screens/deals_screen.dart';
import 'screens/help_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/order_success_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/payments_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/product_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/search_screen.dart';
import 'screens/share_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/track_screen.dart';
import 'screens/wishlist_screen.dart';
import 'widgets/common.dart';
import 'widgets/responsive.dart';

/// Screens reached from the bottom bar; they switch without a slide animation.
const Set<String> tabRoutes = {'/home', '/categories', '/deals', '/orders', '/profile'};

/// Screens that show many products and use the extra room on a laptop.
const Set<String> _wideScreens = {'home', 'categories', 'category', 'deals', 'search', 'wishlist'};

/// Sign-in screens, shown beside the brand panel on a laptop.
const Set<String> _authScreens = {'', 'login', 'otp'};

/// Every screen has a path, like the web reference: `/product/tomato`, `/category/fruits?sub=citrus`.
Route<dynamic> onGenerateRoute(RouteSettings settings) {
  final uri = Uri.parse(settings.name ?? '/');
  final seg = uri.pathSegments;
  final first = seg.isEmpty ? '' : seg.first;
  final second = seg.length > 1 ? seg[1] : '';

  final Widget screen = switch (first) {
    '' => const SplashScreen(),
    'login' => const LoginScreen(),
    'otp' => OtpScreen(phone: uri.queryParameters['phone'] ?? '', devCode: uri.queryParameters['dev']),
    'home' => const HomeScreen(),
    'categories' => const CategoriesScreen(),
    'category' => CategoryScreen(slug: second, initialSub: uri.queryParameters['sub']),
    'product' => ProductScreen(id: second),
    'search' => SearchScreen(initialQuery: uri.queryParameters['q'] ?? ''),
    'cart' => const CartScreen(),
    'checkout' => const CheckoutScreen(),
    'order-success' => OrderSuccessScreen(id: second),
    'track' => TrackScreen(id: second),
    'orders' => const OrdersScreen(),
    'deals' => const DealsScreen(),
    'profile' => ProfileScreen(forOrder: uri.queryParameters['verify'] == 'email'),
    'wishlist' => const WishlistScreen(),
    'addresses' => const AddressesScreen(),
    'area' => AreaScreen(notListed: uri.queryParameters['listed'] == 'no'),
    'payments' => const PaymentsScreen(),
    'notifications' => const NotificationsScreen(),
    'alerts' => const AlertsScreen(),
    'privacy' => const PrivacyScreen(),
    'about' => const AboutScreen(),
    'share' => const ShareScreen(),
    'help' => const HelpScreen(),
    'chat' => const ChatScreen(),
    _ => const NotFoundScreen(),
  };
  final kind = _authScreens.contains(first)
      ? PageKind.auth
      : _wideScreens.contains(first)
          ? PageKind.wide
          : PageKind.narrow;
  final page = ResponsivePage(kind: kind, child: screen);

  if (tabRoutes.contains('/$first') || first.isEmpty) {
    return PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (_, __, ___) => page,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }
  return MaterialPageRoute<void>(settings: settings, builder: (_) => page);
}

/// The start screen, which opens [next] on top of Home when it is a page worth returning to.
Route<dynamic> splashRoute({String? next}) => PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/'),
      pageBuilder: (_, __, ___) => ResponsivePage(kind: PageKind.auth, child: SplashScreen(next: next)),
    );

extension RcNavigation on BuildContext {
  /// Opens a screen on top of the current one.
  void go(String route) => Navigator.of(this).pushNamed(route);

  /// Replaces the current screen.
  void replace(String route) => Navigator.of(this).pushReplacementNamed(route);

  /// Opens a bottom-bar screen. Home becomes the only screen; the others sit just above Home,
  /// so the phone's back button returns to Home.
  void goTab(String route) {
    final nav = Navigator.of(this);
    if (route == '/home') {
      nav.pushNamedAndRemoveUntil('/home', (_) => false);
    } else {
      nav.pushNamedAndRemoveUntil(route, (r) => r.settings.name == '/home');
    }
  }

  /// Clears every screen and starts again from [route] (after login, logout or ordering).
  void restartAt(String route) => Navigator.of(this).pushNamedAndRemoveUntil(route, (_) => false);

  /// Goes back, or to [fallback] when there is nothing to go back to.
  void back([String fallback = '/home']) {
    final nav = Navigator.of(this);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacementNamed(fallback);
    }
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => RcPage(
        nav: false,
        cartBar: false,
        header: const RcTopBar(title: 'Page not found'),
        body: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Page not found',
          text: "The screen you're looking for doesn't exist.",
          action: RcButton(label: 'Go home', onPressed: () => context.restartAt('/home')),
        ),
      );
}
