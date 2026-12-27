import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../models.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/area_picker.dart';
import '../widgets/common.dart';
import '../widgets/phone_prompt.dart';

/// Asked once after signing in: the customer's sector and society.
/// A customer outside the list tells the shop where they live instead.
class AreaScreen extends StatefulWidget {
  const AreaScreen({super.key, this.notListed = false});

  /// Opens on "We don't deliver in your area yet".
  final bool notListed;

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  late String? _societyId = context.read<Store>().societyId;
  late bool _notListed = widget.notListed || context.read<Store>().areaNotListed;

  /// Their place is with the shop already; false while they type it, or change it.
  late bool _sent;
  late final TextEditingController _sector, _society, _city;

  /// Asked only when the account has no name yet (signed in with a mobile number).
  late final bool _askName;
  final _name = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _askName = (context.read<Store>().user?.name ?? '').trim().isEmpty;
    final asked = context.read<Store>().areaRequest;
    _sent = asked != null;
    _sector = TextEditingController(text: asked?.sector);
    _society = TextEditingController(text: asked?.society);
    _city = TextEditingController(text: asked?.city ?? 'Faridabad');
  }

  @override
  void dispose() {
    _sector.dispose();
    _society.dispose();
    _city.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(Store store) work) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await work(context.read<Store>());
    } on ApiException catch (e) {
      toast(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() => _run((store) async {
        await store.chooseArea(_societyId!);
        if (mounted) context.back();
      });

  bool get _complete => [if (_askName) _name, _sector, _society, _city].every((f) => f.text.trim().isNotEmpty);

  /// The place is sent first, so the shop hears about it even if the phone number or email is left for later.
  Future<void> _send() => _run((store) async {
        await store.requestArea(AreaRequest(sector: _sector.text.trim(), society: _society.text.trim(), city: _city.text.trim()));
        if (_askName) await store.updateUser(name: _name.text);
        const why = 'So that we can contact you when we start in your area.';
        if (!mounted) return;
        if (store.user?.needsPhone ?? false) await askForPhone(context, why: why);
        if (!mounted) return;
        if ((store.user?.email ?? '').trim().isEmpty) await askForEmail(context, why: why);
        if (mounted) setState(() => _sent = true);
      });

  Widget _field(TextEditingController controller, String label, String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: RcTextField(
          controller: controller,
          label: label,
          hint: hint,
          capitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Your area'),
      bottomBar: !_notListed
          ? RcButton(label: _saving ? 'Saving…' : 'Continue', expand: true, onPressed: _societyId == null || _saving ? null : _save)
          : _sent
              ? RcButton(label: 'Look around the shop', expand: true, onPressed: () => context.back())
              : RcButton(label: _saving ? 'Sending…' : 'Send my location', expand: true, onPressed: _complete && !_saving ? _send : null),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (_notListed) ...[
          const SizedBox(height: 16),
          Center(child: IconTile(Icons.location_off_outlined, size: 72, round: true, background: c.sunSoft, color: c.foreground)),
          const SizedBox(height: 16),
          Text("We don't deliver in your area yet", textAlign: TextAlign.center, style: display(20, color: c.primary)),
          const SizedBox(height: 8),
          Text(
              _sent
                  ? 'Thank you. We have noted your location and will contact you when we start there. Until then you can look around the shop, but you cannot place an order.'
                  : 'Tell us where you live. We will contact you on your phone or email when we start there.',
              textAlign: TextAlign.center,
              style: sans(14, color: c.mutedForeground, height: 1.5)),
          const SizedBox(height: 20),
          if (_sent) ...[
            Text('${context.watch<Store>().areaRequest ?? ''}', textAlign: TextAlign.center, style: sans(15, weight: FontWeight.w700, color: c.foreground)),
            const SizedBox(height: 8),
            TextButton(onPressed: () => setState(() => _sent = false), child: const Text('Change my location')),
          ] else ...[
            if (_askName) _field(_name, 'Your name', 'Full name'),
            _field(_sector, 'Sector or area', 'Sector 19'),
            _field(_society, 'Society or house address', 'House 12, near the market'),
            _field(_city, 'City', 'Faridabad'),
          ],
          TextButton(onPressed: () => setState(() => _notListed = false), child: const Text('Choose my society')),
        ] else ...[
          Text('Where should we deliver?', style: display(20, color: c.primary)),
          const SizedBox(height: 4),
          Text('Choose your sector, then your society.', style: sans(14, color: c.mutedForeground)),
          const SizedBox(height: 20),
          AreaFields(societyId: _societyId, onChanged: (id) => setState(() => _societyId = id)),
          const SizedBox(height: 12),
          TextButton(onPressed: () => setState(() => _notListed = true), child: const Text('My sector or society is not on the list')),
        ],
      ]),
    );
  }
}
