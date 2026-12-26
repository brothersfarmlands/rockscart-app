import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app.dart';
import '../router.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/area_picker.dart';
import '../widgets/common.dart';

/// Asked once after signing in: the customer's sector and society.
class AreaScreen extends StatefulWidget {
  const AreaScreen({super.key});

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  late String? _societyId = context.read<Store>().societyId;
  late bool _notListed = context.read<Store>().areaNotListed;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<Store>().chooseArea(_societyId!);
      if (mounted) context.back();
    } on ApiException catch (e) {
      toast(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Your area'),
      bottomBar: _notListed
          ? RcButton(
              label: 'Look around the shop',
              expand: true,
              onPressed: () {
                context.read<Store>().markAreaNotListed();
                context.back();
              },
            )
          : RcButton(label: _saving ? 'Saving…' : 'Continue', expand: true, onPressed: _societyId == null || _saving ? null : _save),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (_notListed) ...[
          const SizedBox(height: 24),
          Center(child: IconTile(Icons.location_off_outlined, size: 72, round: true, background: c.sunSoft, color: c.foreground)),
          const SizedBox(height: 16),
          Text("We don't deliver in your area yet", textAlign: TextAlign.center, style: display(20, color: c.primary)),
          const SizedBox(height: 8),
          Text('You can look around the shop, but you cannot place an order yet. We are adding new societies.',
              textAlign: TextAlign.center, style: sans(14, color: c.mutedForeground, height: 1.5)),
          const SizedBox(height: 16),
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
