import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../store.dart';
import '../widgets/common.dart';
import '../widgets/shop_widgets.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final selected = store.selectedAddress;
    return RcPage(
      nav: false,
      cartBar: false,
      header: const RcTopBar(title: 'Saved Addresses', subtitle: 'Tap an address to deliver there', fallback: '/profile'),
      bottomBar: RcButton(label: 'Add New Address', icon: Icons.add_rounded, expand: true, onPressed: () => showAddressForm(context)),
      body: store.addresses.isEmpty
          ? const EmptyState(icon: Icons.place_outlined, title: 'No saved addresses', text: 'Add an address to get your groceries delivered.')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: store.addresses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final a = store.addresses[i];
                return AddressCard(
                  address: a,
                  selected: selected?.id == a.id,
                  onSelect: () {
                    store.selectAddress(a.id);
                    toast('Delivering to ${a.label}');
                  },
                  onEdit: () => showAddressForm(context, address: a),
                  onDelete: () async {
                    final ok = await confirmDialog(context, title: 'Delete this address?', text: '${a.label} · ${a.street}, ${a.city}', confirm: 'Delete');
                    if (ok && await store.deleteAddress(a.id)) toast('Address deleted');
                  },
                  onSetDefault: () async {
                    if (await store.setDefaultAddress(a.id)) toast('${a.label} set as default');
                  },
                );
              },
            ),
    );
  }
}
