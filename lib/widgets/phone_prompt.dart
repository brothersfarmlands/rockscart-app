import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../router.dart';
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

/// The email pop-up. Returns true once an email is saved.
Future<bool> askForEmail(BuildContext context, {String title = 'Add your email', String why = 'You need an email to place orders.'}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final c = dialogContext.rc;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.mail_outline_rounded, color: c.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: display(18, weight: FontWeight.w700, color: c.primary))),
                IconButton(tooltip: 'Close', icon: Icon(Icons.close_rounded, color: c.mutedForeground), onPressed: () => Navigator.pop(dialogContext, false)),
              ]),
              const SizedBox(height: 4),
              Text(why, style: sans(14, color: c.mutedForeground, height: 1.4)),
              const SizedBox(height: 16),
              EmailForm(onDone: () => Navigator.pop(dialogContext, true)),
            ]),
          ),
        ),
      );
    },
  );
  return saved ?? false;
}

/// Email box with a Save button. Used in the pop-up and on the profile page.
/// The email is only typed, never checked, so the server must not use it to open an account.
class EmailForm extends StatefulWidget {
  const EmailForm({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<EmailForm> {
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
      toast('Email saved');
      widget.onDone();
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
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 16),
        RcButton(label: _busy ? 'Saving…' : 'Save email', expand: true, onPressed: _valid && !_busy ? _save : null),
      ]);
}

/// Stops an order without an email: says why, then opens the profile page with the email step.
/// Returns true if the customer saved the email there and came back.
Future<bool> sendToProfileForEmail(BuildContext context) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final c = dialogContext.rc;
      return AlertDialog(
        icon: Icon(Icons.mail_lock_outlined, size: 36, color: c.primary),
        title: Text('Email is needed to order', textAlign: TextAlign.center, style: display(18, weight: FontWeight.w700, color: c.primary)),
        content: Text('Please add your email before you place an order. Your cart stays as it is.', textAlign: TextAlign.center, style: sans(14, color: c.mutedForeground, height: 1.4)),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actionsOverflowDirection: VerticalDirection.up,
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text('Not now', style: sans(14, weight: FontWeight.w700, color: c.mutedForeground))),
          RcButton(label: 'Go to my profile', onPressed: () => Navigator.pop(dialogContext, true)),
        ],
      );
    },
  );
  if (go != true || !context.mounted) return false;
  return await Navigator.of(context).pushNamed('/profile?add=email') == true;
}

/// Name, and a way to change the email.
void editProfile(BuildContext context) {
  final store = context.read<Store>();
  final name = TextEditingController(text: store.user?.name ?? '');
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final c = dialogContext.rc;
      final email = store.user?.email ?? '';
      return AlertDialog(
        title: Text('Edit profile', style: display(18, weight: FontWeight.w700, color: c.primary)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RcTextField(controller: name, label: 'Full name', capitalization: TextCapitalization.words),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Email', style: sans(12, weight: FontWeight.w700, color: c.mutedForeground)),
                  Text(email.isEmpty ? 'Not added yet' : email, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, color: c.foreground)),
                ]),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  askForEmail(context, title: email.isEmpty ? 'Add your email' : 'Change your email', why: 'We use it for your orders.');
                },
                child: Text(email.isEmpty ? 'Add' : 'Change', style: sans(14, weight: FontWeight.w700, color: c.leaf)),
              ),
            ]),
            const SizedBox(height: 16),
            RcButton(
              label: 'Save',
              expand: true,
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                try {
                  await store.updateUser(name: name.text);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  toast('Profile updated');
                } on ApiException catch (e) {
                  toast(e.message);
                }
              },
            ),
          ]),
        ),
      );
    },
  );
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

/// "Your profile is 60% complete" card for whatever is still missing: email, mobile number or name.
/// On the profile page ([showForm]) the email step is filled in right there.
class ProfileCompletionCard extends StatelessWidget {
  const ProfileCompletionCard({super.key, this.showForm = false, this.onEmailDone});
  final bool showForm;
  final VoidCallback? onEmailDone;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final user = context.watch<Store>().user;
    if (user == null) return const SizedBox.shrink();
    final pct = user.completionPercent;
    if (pct >= 100) return const SizedBox.shrink();
    final (String text, String button, VoidCallback onTap) = user.needsEmail
        ? ('Add your email to place orders.', 'Complete', () => context.goTab('/profile'))
        : user.needsPhone
            ? ('Add your mobile number for delivery updates.', 'Add', () => askForPhone(context))
            : ('Add your name so we know what to call you.', 'Add', () => editProfile(context));
    final form = showForm && user.needsEmail;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.leafSoft, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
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
              Text(text, style: sans(12, color: c.mutedForeground)),
            ]),
          ),
          if (!form) ...[const SizedBox(width: 8), RcButton(label: button, size: RcButtonSize.sm, onPressed: onTap)],
        ]),
        if (form) ...[const SizedBox(height: 16), EmailForm(onDone: onEmailDone ?? () {})],
      ]),
    );
  }
}

/// After signing in and each time the app is opened: the email pop-up until an email is saved,
/// then the delivery area, then once for a missing mobile number.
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
      if ((store.user?.needsEmail ?? false) && !store.emailPromptShown) {
        store.emailPromptShown = true;
        await askForEmail(context);
      }
      if (!mounted) return;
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
