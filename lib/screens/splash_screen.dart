import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../catalogue.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.next});

  /// The page the website was opened on.
  final String? next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))..forward();
  String? _error;

  /// The server can take about a minute to wake up, so the shop keeps trying by itself for a while.
  static const int _maxAutoRetries = 12;
  Timer? _retry;
  int _autoRetries = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Loads the catalogue and signs back in, showing the logo for at least a moment.
  Future<void> _start() async {
    _retry?.cancel();
    final store = context.read<Store>();
    try {
      final signedIn = await Future.wait([
        Future<void>.delayed(const Duration(milliseconds: 1200)),
        if (!Catalogue.isLoaded) Catalogue.load(store.api),
      ]).then((_) async => store.user != null || await store.restoreSession());
      if (!mounted) return;
      final nav = Navigator.of(context);
      context.restartAt(signedIn ? '/home' : '/login');
      final next = widget.next ?? '';
      if (signedIn && const ['/product/', '/category/', '/track/'].any(next.startsWith)) nav.pushNamed(next);
    } on ApiException catch (e) {
      if (!mounted) return;
      final waking = e.isNetwork || e.status >= 500;
      setState(() => _error = waking && _autoRetries < _maxAutoRetries ? 'This is taking longer than usual. Still trying…' : e.message);
      if (waking && _autoRetries < _maxAutoRetries) {
        _autoRetries++;
        _retry = Timer(const Duration(seconds: 5), _start);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong while loading the shop.');
    }
  }

  void _tryAgain() {
    _autoRetries = 0;
    setState(() => _error = null);
    _start();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    Widget circle(double size, Color color) => Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(children: [
        Positioned(left: -96, top: -96, child: circle(288, c.leafSoft)),
        Positioned(right: -80, bottom: -128, child: circle(320, c.primary)),
        Positioned(right: 160, bottom: -40, child: circle(96, c.sun.withValues(alpha: 0.8))),
        Center(
          child: ScaleTransition(
            scale: CurvedAnimation(parent: _pop, curve: Curves.easeOutBack),
            child: Semantics(label: 'RocksCart. Freshness at your doorstep', child: const RcLogo(width: 256)),
          ),
        ),
        if (_error != null)
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center, style: sans(14, color: c.foreground)),
                  const SizedBox(height: 12),
                  RcButton(label: 'Try again', icon: Icons.refresh_rounded, onPressed: _tryAgain),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
