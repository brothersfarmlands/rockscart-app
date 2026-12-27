import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'common.dart';

/// Two choices, sector and then society, from the list the shop delivers to.
/// Used after signing in and in the address form.
class AreaFields extends StatefulWidget {
  const AreaFields({super.key, required this.societyId, required this.onChanged, this.error});

  /// The chosen society, or null.
  final String? societyId;
  final ValueChanged<String?> onChanged;
  final String? error;

  @override
  State<AreaFields> createState() => _AreaFieldsState();
}

class _AreaFieldsState extends State<AreaFields> {
  /// A sector chosen before its society.
  String? _sectorId;
  String? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      await context.read<Store>().loadAreas();
      if (mounted && _problem != null) setState(() => _problem = null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
  }

  Future<T?> _choose<T>(String title, List<({T value, String name})> options, T? current) => showRcSheet<T>(
        context,
        title: title,
        builder: (sheetContext) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final o in options)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(o.name, style: sans(15, weight: FontWeight.w600, color: sheetContext.rc.foreground)),
              trailing: RadioDot(selected: o.value == current),
              onTap: () => Navigator.pop(sheetContext, o.value),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    final areas = context.watch<Store>().areas;
    if (areas.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: _problem == null
            ? const Center(child: CircularProgressIndicator())
            : Column(children: [
                Text(_problem!, textAlign: TextAlign.center, style: sans(14, color: c.destructive)),
                TextButton(onPressed: _load, child: const Text('Try again')),
              ]),
      );
    }
    final chosen = findArea(areas, widget.societyId);
    final sector = chosen?.sector ?? areas.where((s) => s.id == _sectorId).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SelectBox(
        label: 'Sector',
        value: sector?.name,
        hint: 'Choose your sector',
        onTap: () async {
          final id = await _choose('Choose your sector', [for (final s in areas) (value: s.id, name: s.name)], sector?.id);
          if (id == null || id == sector?.id || !mounted) return;
          setState(() => _sectorId = id);
          widget.onChanged(null);
        },
      ),
      const SizedBox(height: 12),
      _SelectBox(
        label: 'Society',
        value: chosen?.society.name,
        hint: sector == null ? 'Choose the sector first' : 'Choose your society',
        onTap: sector == null
            ? null
            : () async {
                final id = await _choose('Societies in ${sector.name}', [for (final y in sector.societies) (value: y.id, name: y.name)], chosen?.society.id);
                if (id != null) widget.onChanged(id);
              },
      ),
      if (widget.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(widget.error!, style: sans(12, weight: FontWeight.w600, color: c.destructive)),
        ),
    ]);
  }
}

class _SelectBox extends StatelessWidget {
  const _SelectBox({required this.label, required this.value, required this.hint, required this.onTap});
  final String label, hint;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.rc;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: sans(12, weight: FontWeight.w700, color: c.mutedForeground)),
      const SizedBox(height: 4),
      Semantics(
        button: true,
        enabled: onTap != null,
        label: '$label: ${value ?? hint}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: onTap == null ? c.muted : c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.input),
            ),
            child: Row(children: [
              Expanded(
                child: Text(value ?? hint,
                    style: sans(15, weight: value == null ? FontWeight.w400 : FontWeight.w700, color: value == null ? c.mutedForeground : c.foreground)),
              ),
              Icon(Icons.keyboard_arrow_down_rounded, color: c.mutedForeground),
            ]),
          ),
        ),
      ),
    ]);
  }
}
