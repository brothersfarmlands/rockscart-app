import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final store = context.watch<Store>();

    Widget section(String type, String title) {
      final list = store.payments.where((p) => p.type == type).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GroupTitle(title),
        RowsCard(children: [
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(alignment: Alignment.centerLeft, child: Text('No ${title.toLowerCase()} saved yet.', style: sans(14, color: c.mutedForeground))),
            ),
          for (final p in list)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                IconTile(p.type == 'upi' ? Icons.smartphone_rounded : Icons.credit_card_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(14, weight: FontWeight.w700, color: c.foreground))),
                      if (p.isDefault) ...[const SizedBox(width: 8), const Pill('DEFAULT', size: 10)],
                    ]),
                    Text(p.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: sans(12, color: c.mutedForeground)),
                    if (!p.isDefault)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => store.setDefaultPayment(p.id),
                        child: Padding(padding: const EdgeInsets.only(top: 4), child: Text('Set as default', style: sans(12, weight: FontWeight.w700, color: c.leaf))),
                      ),
                  ]),
                ),
                Semantics(
                  button: true,
                  label: 'Remove ${p.label}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      store.removePayment(p.id);
                      toast('Payment method removed');
                    },
                    child: Padding(padding: const EdgeInsets.all(8), child: Icon(Icons.delete_outline_rounded, size: 18, color: c.mutedForeground)),
                  ),
                ),
              ]),
            ),
        ]),
      ]);
    }

    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Payment Settings', fallback: '/profile'),
      bottomBar: RcButton(
        label: 'Add Payment Method',
        icon: Icons.add_rounded,
        expand: true,
        onPressed: () => showRcSheet<void>(context, title: 'Add payment method', description: '🔒 Secured & encrypted', builder: (_) => _PaymentForm(store: store)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        section('upi', 'UPI'),
        const SizedBox(height: 20),
        section('card', 'Cards'),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.verified_user_outlined, size: 24, color: c.leaf),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Your payment info is secure', style: sans(14, weight: FontWeight.w800, color: c.primary)),
                const SizedBox(height: 2),
                Text(
                  'Card details are tokenised as per RBI guidelines. We never store your CVV, and every transaction is protected with 256-bit encryption.',
                  style: sans(12, color: c.mutedForeground, height: 1.5),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({required this.store});
  final Store store;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  int _type = 0; // 0 = UPI, 1 = card
  final _upi = TextEditingController();
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _expiry = TextEditingController();

  @override
  void dispose() {
    for (final controller in [_upi, _number, _name, _expiry]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (_type == 0) {
      final upi = _upi.text.trim();
      if (!RegExp(r'^[\w.-]{2,}@[a-zA-Z]{2,}$').hasMatch(upi)) {
        toast('Enter a valid UPI ID, e.g. name@okaxis');
        return;
      }
      widget.store.addPayment(type: 'upi', label: 'UPI ID', detail: upi);
    } else {
      final digits = _number.text.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 16 || _name.text.trim().isEmpty || !RegExp(r'^\d{2}/\d{2}$').hasMatch(_expiry.text)) {
        toast('Please complete all card details');
        return;
      }
      widget.store.addPayment(type: 'card', label: "${_name.text.trim()}'s Card", detail: '•••• ${digits.substring(digits.length - 4)} · Exp ${_expiry.text}');
    }
    Navigator.pop(context);
    toast('Payment method saved');
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SegmentedTabs(labels: const ['UPI ID', 'Debit / Credit card'], index: _type, onChanged: (i) => setState(() => _type = i)),
      const SizedBox(height: 12),
      if (_type == 0)
        RcTextField(controller: _upi, hint: 'yourname@okaxis', keyboardType: TextInputType.emailAddress)
      else ...[
        RcTextField(controller: _number, hint: 'Card number', keyboardType: TextInputType.number, inputFormatters: [_GroupedDigits(16, 4, ' ')]),
        const SizedBox(height: 12),
        RcTextField(controller: _name, hint: 'Name on card', capitalization: TextCapitalization.words),
        const SizedBox(height: 12),
        RcTextField(controller: _expiry, hint: 'Expiry (MM/YY)', keyboardType: TextInputType.number, inputFormatters: [_GroupedDigits(4, 2, '/')]),
      ],
      const SizedBox(height: 12),
      RcButton(label: 'Save', expand: true, onPressed: _save),
    ]);
  }
}

/// Keeps only digits and inserts [separator] after every [group] digits.
class _GroupedDigits extends TextInputFormatter {
  _GroupedDigits(this.maxDigits, this.group, this.separator);
  final int maxDigits, group;
  final String separator;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) digits = digits.substring(0, maxDigits);
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % group == 0) out.write(separator);
      out.write(digits[i]);
    }
    final text = out.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
