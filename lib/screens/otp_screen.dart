import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phone, this.devCode});
  final String phone;

  /// The code itself, which the API returns only in development.
  final String? devCode;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  int _seconds = 30;
  Timer? _timer;
  bool _verifying = false;
  String? _error;
  late String? _devCode = widget.devCode;

  /// Length of the code: the one sent in development tells us; otherwise 4.
  int get _length => _devCode?.length ?? 4;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer([int seconds = 30]) {
    _timer?.cancel();
    setState(() => _seconds = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _seconds--);
      if (_seconds <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_code.text.length != _length || _verifying) return;
    final store = context.read<Store>();
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await store.verifyOtp(widget.phone, _code.text, whatsappOptIn: store.pref('whatsapp'));
      if (!mounted) return;
      final name = store.user?.name ?? '';
      toast(name.isEmpty ? 'Welcome to RocksCart!' : 'Welcome back, $name!');
      context.restartAt('/home');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _code.clear();
      });
      _focus.requestFocus();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    try {
      final dev = await context.read<Store>().requestOtp(widget.phone);
      if (!mounted) return;
      setState(() => _devCode = dev ?? _devCode);
      _startTimer();
      if (!context.read<Store>().smsFailed) toast('A new code has been sent');
    } on ApiException catch (e) {
      if (!mounted) return;
      final wait = e.details is Map ? ((e.details as Map)['retryAfterSeconds'] as num?)?.toInt() : null;
      if (wait != null) _startTimer(wait);
      toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final code = _code.text;
    return RcPage(
      nav: false,
      cartBar: false,
      bottomBar: RcButton(label: _verifying ? 'Verifying…' : 'Verify & Continue', expand: true, onPressed: code.length == _length && !_verifying ? _verify : null),
      body: ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 24), children: [
        const Align(alignment: Alignment.centerLeft, child: RcBackButton(fallback: '/login')),
        const SizedBox(height: 32),
        Align(alignment: Alignment.centerLeft, child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(16)),
          child: Icon(Icons.sms_outlined, size: 32, color: c.primary),
        )),
        const SizedBox(height: 20),
        Text('Verify your number', style: display(24, color: c.primary)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: "We've sent a $_length-digit code to "),
            TextSpan(text: '+91 ${widget.phone.isEmpty ? 'XXXXXXXXXX' : widget.phone}', style: sans(14, weight: FontWeight.w700, color: c.foreground)),
          ]),
          style: sans(14, color: c.mutedForeground),
        ),
        const SizedBox(height: 32),
        // One hidden text box captures the digits; the four boxes show them.
        Stack(alignment: Alignment.center, children: [
          Opacity(
            opacity: 0,
            child: TextField(
              controller: _code,
              focusNode: _focus,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_length)],
              onChanged: (v) {
                setState(() {});
                if (v.length == _length) _verify();
              },
            ),
          ),
          Semantics(
            label: 'One-time password',
            textField: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focus.requestFocus(),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _length; i++)
                  Container(
                    width: _length > 4 ? 44 : 60,
                    height: 64,
                    margin: EdgeInsets.symmetric(horizontal: _length > 4 ? 4 : 6),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: i == code.length ? c.leaf : c.input, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(i < code.length ? code[i] : '', style: display(24, color: c.foreground)),
                  ),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        if (_error != null) Text(_error!, textAlign: TextAlign.center, style: sans(13, weight: FontWeight.w600, color: c.destructive)),
        // Keep showing the development code after a wrong try, so the customer can type it again.
        if (_devCode != null)
          Text(context.read<Store>().smsFailed ? 'The SMS could not be sent. Use this code: $_devCode' : 'Test shop: your code is $_devCode', textAlign: TextAlign.center, style: sans(12, color: c.mutedForeground)),
        const SizedBox(height: 24),
        Wrap(alignment: WrapAlignment.center, children: [
          Text("Didn't receive the code? ", style: sans(14, color: c.mutedForeground)),
          if (_seconds > 0)
            Text('Resend in 0:${_seconds.toString().padLeft(2, '0')}', style: sans(14, weight: FontWeight.w700, color: c.foreground))
          else
            GestureDetector(
              onTap: _resend,
              child: Text('Resend OTP', style: sans(14, weight: FontWeight.w700, color: c.leaf)),
            ),
        ]),
      ]),
    );
  }
}
