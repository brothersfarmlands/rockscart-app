import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../catalogue.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))..forward();
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Loads the catalogue and signs back in, showing the logo for at least a moment.
  Future<void> _start() async {
    if (_error != null) setState(() => _error = null);
    final store = context.read<Store>();
    try {
      final signedIn = await Future.wait([
        Future<void>.delayed(const Duration(milliseconds: 1200)),
        if (!Catalogue.isLoaded) Catalogue.load(store.api),
      ]).then((_) async => store.user != null || await store.restoreSession());
      if (!mounted) return;
      context.restartAt(signedIn ? '/home' : '/login');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong while loading the shop.');
    }
  }

  @override
  void dispose() {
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
                  RcButton(label: 'Try again', icon: Icons.refresh_rounded, onPressed: _start),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
