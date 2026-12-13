import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../google_auth.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  bool _sending = false;
  bool _google = false;

  bool get _valid => RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text);

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_valid || _sending) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final phone = _phone.text;
    try {
      final devCode = await context.read<Store>().requestOtp(phone);
      if (!mounted) return;
      context.go('/otp?phone=$phone${devCode == null ? '' : '&dev=$devCode'}');
    } on ApiException catch (e) {
      if (!mounted) return;
      // A code sent moments ago is still valid: go and enter it.
      if (e.code == 'otp_wait') {
        context.go('/otp?phone=$phone');
      } else {
        toast(e.message);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _continueWithGoogle() async {
    if (_google || _sending) return;
    if (!GoogleAuth.available) {
      toast('Google sign-in works in the Android app. Please use your mobile number here.');
      return;
    }
    final store = context.read<Store>();
    setState(() => _google = true);
    try {
      final idToken = await GoogleAuth.signIn();
      if (idToken == null || !mounted) return;
      await store.firebaseSignIn(idToken, whatsappOptIn: store.pref('whatsapp'));
      if (!mounted) return;
      final name = store.user?.name ?? '';
      toast(name.isEmpty ? 'Welcome to RocksCart!' : 'Welcome, $name!');
      context.restartAt('/home');
    } on ApiException catch (e) {
      if (mounted) toast(e.message);
    } catch (_) {
      if (mounted) toast('Google sign-in did not work. Please try again or use your mobile number.');
    } finally {
      if (mounted) setState(() => _google = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();
    final link = sans(12, weight: FontWeight.w700, color: c.primary, decoration: TextDecoration.underline);
    return Scaffold(
      backgroundColor: c.surface,
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c.headerGradient)),
                  padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 40, 24, 64),
                  child: const Center(child: RcLogo(width: 208)),
                ),
                Expanded(
                  child: Transform.translate(
                    offset: const Offset(0, -24),
                    child: Container(
                      decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
                      padding: EdgeInsets.fromLTRB(24, 32, 24, 8 + MediaQuery.paddingOf(context).bottom),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Login or Sign up', style: display(24, color: c.primary)),
                        const SizedBox(height: 4),
                        Text('Enter your mobile number to get started', style: sans(14, color: c.mutedForeground)),
                        const SizedBox(height: 24),
                        Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.input, width: 2)),
                          child: Row(children: [
                            Icon(Icons.smartphone_rounded, size: 21, color: c.primary),
                            const SizedBox(width: 12),
                            Text('+91', style: sans(16, weight: FontWeight.w700, color: c.foreground)),
                            const SizedBox(width: 12),
                            Container(width: 1, height: 24, color: c.border),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) => _continue(),
                                style: sans(16, weight: FontWeight.w700, color: c.foreground, spacing: 1),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  hintText: 'Enter mobile number',
                                  hintStyle: sans(16, color: c.mutedForeground),
                                ),
                              ),
                            ),
                          ]),
                        ),
                        if (_phone.text.length == 10 && !_valid)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('Please enter a valid Indian mobile number.', style: sans(12, weight: FontWeight.w600, color: c.destructive)),
                          ),
                        const SizedBox(height: 16),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => store.setPref('whatsapp', !store.pref('whatsapp')),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(6, 2, 16, 2),
                            decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(16)),
                            child: Row(children: [
                              Checkbox(value: store.pref('whatsapp'), onChanged: (v) => store.setPref('whatsapp', v ?? false)),
                              Expanded(child: Text('Receive order updates and offers on WhatsApp', style: sans(14, weight: FontWeight.w600, color: c.primary))),
                              const SizedBox(width: 8),
                              Icon(Icons.chat_bubble_outline_rounded, size: 20, color: c.leaf),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 16),
                        RcButton(label: _sending ? 'Sending code…' : 'Continue', expand: true, onPressed: _valid && !_sending ? _continue : null),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Row(children: [
                            Expanded(child: Divider(color: c.border)),
                            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('OR', style: sans(12, weight: FontWeight.w600, color: c.mutedForeground))),
                            Expanded(child: Divider(color: c.border)),
                          ]),
                        ),
                        Semantics(
                          button: true,
                          child: GestureDetector(
                            onTap: _continueWithGoogle,
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF747775))),
                              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                const SizedBox(width: 18, height: 18, child: CustomPaint(painter: _GoogleG())),
                                const SizedBox(width: 10),
                                Text(_google ? 'Signing in…' : 'Continue with Google', style: sans(14, weight: FontWeight.w600, color: const Color(0xFF1F1F1F))),
                              ]),
                            ),
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 32),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.verified_user_outlined, size: 16, color: c.leaf),
                          const SizedBox(width: 6),
                          Text('100% safe & secure', style: sans(12, weight: FontWeight.w600, color: c.primary)),
                        ]),
                        const SizedBox(height: 8),
                        Wrap(alignment: WrapAlignment.center, children: [
                          Text('By continuing, you agree to our ', style: sans(12, color: c.mutedForeground)),
                          GestureDetector(onTap: () => context.go('/privacy'), child: Text('Terms of Service', style: link)),
                          Text(' and ', style: sans(12, color: c.mutedForeground)),
                          GestureDetector(onTap: () => context.go('/privacy'), child: Text('Privacy Policy', style: link)),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Google's multicolour "G", drawn from the official 24×24 artwork.
class _GoogleG extends CustomPainter {
  const _GoogleG();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final blue = Path()
      ..moveTo(23.49, 12.27)
      ..cubicTo(23.49, 11.48, 23.42, 10.73, 23.3, 10)
      ..lineTo(12, 10)
      ..lineTo(12, 14.51)
      ..lineTo(18.47, 14.51)
      ..cubicTo(18.18, 15.99, 17.33, 17.24, 16.07, 18.09)
      ..lineTo(16.07, 21.09)
      ..lineTo(19.93, 21.09)
      ..cubicTo(22.19, 19, 23.49, 15.92, 23.49, 12.27)
      ..close();
    final green = Path()
      ..moveTo(12, 24)
      ..cubicTo(15.24, 24, 17.95, 22.92, 19.93, 21.09)
      ..lineTo(16.07, 18.09)
      ..cubicTo(14.99, 18.81, 13.62, 19.25, 12, 19.25)
      ..cubicTo(8.87, 19.25, 6.22, 17.14, 5.27, 14.29)
      ..lineTo(1.29, 14.29)
      ..lineTo(1.29, 17.38)
      ..cubicTo(3.26, 21.3, 7.31, 24, 12, 24)
      ..close();
    final yellow = Path()
      ..moveTo(5.27, 14.29)
      ..cubicTo(5.02, 13.57, 4.89, 12.8, 4.89, 12)
      ..cubicTo(4.89, 11.2, 5.03, 10.43, 5.27, 9.71)
      ..lineTo(5.27, 6.62)
      ..lineTo(1.29, 6.62)
      ..cubicTo(0.47, 8.24, 0, 10.06, 0, 12)
      ..cubicTo(0, 13.94, 0.47, 15.76, 1.29, 17.38)
      ..lineTo(5.27, 14.29)
      ..close();
    final red = Path()
      ..moveTo(12, 4.75)
      ..cubicTo(13.77, 4.75, 15.35, 5.36, 16.6, 6.55)
      ..lineTo(20.02, 3.13)
      ..cubicTo(17.95, 1.19, 15.24, 0, 12, 0)
      ..cubicTo(7.31, 0, 3.26, 2.7, 1.29, 6.62)
      ..lineTo(5.27, 9.71)
      ..cubicTo(6.22, 6.86, 8.87, 4.75, 12, 4.75)
      ..close();
    canvas.drawPath(blue, Paint()..color = const Color(0xFF4285F4));
    canvas.drawPath(green, Paint()..color = const Color(0xFF34A853));
    canvas.drawPath(yellow, Paint()..color = const Color(0xFFFBBC05));
    canvas.drawPath(red, Paint()..color = const Color(0xFFEA4335));
  }

  @override
  bool shouldRepaint(_GoogleG oldDelegate) => false;
}
