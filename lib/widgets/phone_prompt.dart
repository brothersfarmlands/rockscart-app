import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

/// Asks a signed-in customer without a mobile number (Google sign-in) to add and verify one.
/// Returns true once the number is saved.
Future<bool> askForPhone(BuildContext context, {String why = 'We need it for delivery updates and to reach you about your order.'}) async {
  final saved = await showRcSheet<bool>(
    context,
    title: 'Add your mobile number',
    description: why,
    leading: Icon(Icons.smartphone_rounded, color: context.rc.primary),
    builder: (_) => const _PhoneForm(),
  );
  return saved ?? false;
}

/// Asks for an email address, which every order needs. It is only typed, not checked with a code.
/// Returns true once it is saved.
Future<bool> askForEmail(BuildContext context, {String why = 'We need it with your order.'}) async {
  final saved = await showRcSheet<bool>(
    context,
    title: 'Add your email',
    description: why,
    leading: Icon(Icons.mail_outline_rounded, color: context.rc.primary),
    builder: (_) => const _EmailForm(),
  );
  return saved ?? false;
}

class _EmailForm extends StatefulWidget {
  const _EmailForm();

  @override
  State<_EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<_EmailForm> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _valid => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(_email.text.trim());

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Store>().updateUser(email: _email.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RcTextField(
          controller: _email,
          label: 'Email',
          hint: 'name@example.com',
          error: _error,
          keyboardType: TextInputType.emailAddress,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
          autofocus: true,
        ),
        const SizedBox(height: 16),
        RcButton(label: _busy ? 'Saving…' : 'Save email', expand: true, onPressed: _valid && !_busy ? _save : null),
      ]);
}

class _PhoneForm extends StatefulWidget {
  const _PhoneForm();

  @override
  State<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<_PhoneForm> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false, _busy = false;
  String? _error;

  bool get _validPhone => RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text);

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_validPhone || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final dev = await context.read<Store>().requestOtp(_phone.text);
      if (!mounted) return;
      setState(() => _codeSent = true);
      if (dev != null) _code.text = dev; // Staging only: the server shows the code instead of texting it.
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'otp_wait') {
        setState(() => _codeSent = true);
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length < 4 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Store>().addPhone(_phone.text, _code.text);
      if (!mounted) return;
      toast('Mobile number added');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RcTextField(
        controller: _phone,
        label: 'Mobile number (+91)',
        hint: '10-digit mobile number',
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
        onChanged: (_) => setState(() {
          _codeSent = false;
          _code.clear();
        }),
        autofocus: true,
      ),
      if (_codeSent) ...[
        const SizedBox(height: 12),
        RcTextField(
          controller: _code,
          label: 'Code sent by SMS',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _verify(),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: sans(12, weight: FontWeight.w600, color: c.destructive)),
      ],
      const SizedBox(height: 16),
      _codeSent
          ? RcButton(label: _busy ? 'Checking…' : 'Verify and save', expand: true, onPressed: _code.text.length >= 4 && !_busy ? _verify : null)
          : RcButton(label: _busy ? 'Sending code…' : 'Send code', expand: true, onPressed: _validPhone && !_busy ? _send : null),
      TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Later', style: sans(14, weight: FontWeight.w700, color: c.mutedForeground))),
    ]);
  }
}

/// "Profile 66% complete" card with a button to add the missing mobile number.
class ProfileCompletionCard extends StatelessWidget {
  const ProfileCompletionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final user = context.watch<Store>().user;
    if (user == null || !user.needsPhone) return const SizedBox.shrink();
    final pct = user.completionPercent;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        SizedBox(
          width: 44,
          height: 44,
          child: Stack(alignment: Alignment.center, children: [
            CircularProgressIndicator(value: pct / 100, strokeWidth: 4, color: c.primary, backgroundColor: c.background),
            Text('$pct%', style: sans(11, weight: FontWeight.w700, color: c.primary)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your profile is $pct% complete', style: sans(14, weight: FontWeight.w700, color: c.primary)),
            Text('Add your mobile number for delivery updates.', style: sans(12, color: c.mutedForeground)),
          ]),
        ),
        const SizedBox(width: 8),
        RcButton(label: 'Add', size: RcButtonSize.sm, onPressed: () => askForPhone(context)),
      ]),
    );
  }
}

/// After signing in: asks for the delivery area, then once per app launch for a missing mobile number.
class WelcomeSteps extends StatefulWidget {
  const WelcomeSteps({super.key});

  @override
  State<WelcomeSteps> createState() => _WelcomeStepsState();
}

class _WelcomeStepsState extends State<WelcomeSteps> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final store = context.read<Store>();
      if (store.needsArea) await Navigator.of(context).pushNamed('/area');
      if (!mounted) return;
      final user = store.user;
      if (user == null || !user.needsPhone || store.phonePromptShown) return;
      store.phonePromptShown = true;
      askForPhone(context);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
