import 'package:flutter/material.dart';

import 'common.dart';
import 'documents.dart';
import 'models.dart';
import 'store.dart';

void openRepair(BuildContext context, Store store, Repair? repair) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => repair == null
          ? RepairForm(store: store)
          : RepairScreen(store: store, repair: repair),
    ),
  );
}

class PriceListScreen extends StatelessWidget {
  const PriceListScreen({super.key, required this.store});
  final Store store;

  Future<void> _edit(BuildContext context, int index) async {
    final old = index < 0 ? null : store.priceList[index];
    final v = await askFields(
      context,
      old == null ? 'Add repair price' : 'Edit price',
      ['Repair (e.g. Screen - Tecno Spark)', 'Price (K)'],
      initial: old == null
          ? null
          : [old.name, (old.price / 100).toStringAsFixed(2)],
      types: [null, numberKeys],
    );
    if (v == null || !context.mounted) return;
    final price = parseMoney(v[1]);
    if (v[0].trim().isEmpty || price == null) {
      toast(context, 'Not saved: enter a name and price');
      return;
    }
    store.setPrice(index, PriceItem(v[0].trim(), price));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Repair price list')),
        body: store.priceList.isEmpty
            ? const Center(child: Text('Add your repair prices'))
            : ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  for (var i = 0; i < store.priceList.length; i++)
                    Card(
                      color: Colors.white,
                      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Palette.orangeTint,
                          child: Icon(Icons.build, color: Palette.orange),
                        ),
                        title: Text(store.priceList[i].name),
                        subtitle: Text(money(store.priceList[i].price)),
                        onTap: () => _edit(context, i),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => store.setPrice(i, null),
                        ),
                      ),
                    ),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(context, -1),
          icon: const Icon(Icons.add),
          label: const Text('Add price'),
        ),
      ),
    );
  }
}

/// Create a repair job, or edit one that already exists.
class RepairForm extends StatefulWidget {
  const RepairForm({super.key, required this.store, this.repair});
  final Store store;
  final Repair? repair;

  @override
  State<RepairForm> createState() => _RepairFormState();
}

class _RepairFormState extends State<RepairForm> {
  // Edit a copy, so that leaving the screen discards the changes.
  late final Repair r = widget.repair == null
      ? widget.store.newRepair()
      : Repair.fromJson(widget.repair!.toJson());

  bool get _owner => widget.store.isOwner;

  Widget _field(String label, String value, void Function(String) onChanged,
      {TextInputType? type}) {
    return TextFormField(
      initialValue: value,
      keyboardType: type,
      decoration: InputDecoration(labelText: label),
      onChanged: onChanged,
    );
  }

  Future<void> _addFromList() async {
    final item = await showModalBottomSheet<PriceItem>(
      context: context,
      builder: (context) => ListView(
        children: [
          if (widget.store.priceList.isEmpty)
            const ListTile(
                title: Text('Price list is empty. The owner adds prices '
                    'from the menu at the top.')),
          for (final i in widget.store.priceList)
            ListTile(
              title: Text(i.name),
              trailing: Text(money(i.price)),
              onTap: () => Navigator.pop(context, i),
            ),
        ],
      ),
    );
    if (item != null && mounted) setState(() => r.items.add(item));
  }

  /// Change a charge for this job only, or add one that is not on the list.
  Future<void> _editCharge(int index) async {
    final old = index < 0 ? null : r.items[index];
    final v = await askFields(
      context,
      'Charge',
      ['Description', 'Price (K)'],
      initial: old == null
          ? null
          : [old.name, (old.price / 100).toStringAsFixed(2)],
      types: [null, numberKeys],
    );
    if (v == null || !mounted) return;
    final price = parseMoney(v[1]);
    if (v[0].trim().isEmpty || price == null) {
      toast(context, 'Enter a description and price');
      return;
    }
    final item = PriceItem(v[0].trim(), price);
    setState(() {
      if (index < 0) {
        r.items.add(item);
      } else {
        r.items[index] = item;
      }
    });
  }

  void _save() {
    if (r.customer.trim().isEmpty ||
        r.phone.trim().isEmpty ||
        r.device.trim().isEmpty ||
        r.fault.trim().isEmpty ||
        r.items.isEmpty) {
      toast(context, 'Enter name, phone, device, fault and at least one charge');
      return;
    }
    if (r.total < r.paid) {
      toast(context, 'Total cannot be less than the ${money(r.paid)} paid');
      return;
    }
    widget.store.saveRepair(r);
    Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Repair #${r.number}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field('Customer name', r.customer, (v) => r.customer = v),
            _field('Customer phone', r.phone, (v) => r.phone = v,
                type: TextInputType.phone),
            _field('Device (e.g. Samsung A14)', r.device, (v) => r.device = v),
            _field('IMEI / serial number', r.imei, (v) => r.imei = v),
            _field('Phone fault', r.fault, (v) => r.fault = v),
            _field('Condition and items left (scratches, SIM, cover)',
                r.condition, (v) => r.condition = v),
            _field('Warranty (days)', '${r.warrantyDays}',
                (v) => r.warrantyDays = int.tryParse(v) ?? 0,
                type: TextInputType.number),
            if (_owner)
              _field(
                  'Parts cost to you (K, not printed)',
                  (r.partsCost / 100).toStringAsFixed(2),
                  (v) => r.partsCost = parseMoney(v) ?? 0,
                  type: numberKeys),
            const SizedBox(height: 16),
            for (var i = 0; i < r.items.length; i++)
              Card(
                color: Palette.orangeTint,
                child: ListTile(
                  title: Text(r.items[i].name),
                  subtitle: Text(money(r.items[i].price)),
                  onTap: _owner ? () => _editCharge(i) : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => r.items.removeAt(i)),
                  ),
                ),
              ),
            OutlinedButton(
              onPressed: _addFromList,
              child: const Text('Add from price list'),
            ),
            if (_owner)
              TextButton(
                onPressed: () => _editCharge(-1),
                child: const Text('Add other charge'),
              ),
            Text('Total: ${money(r.total)}',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            FilledButton(onPressed: _save, child: const Text('Save invoice')),
          ],
        ),
      ),
    );
  }
}

class RepairScreen extends StatelessWidget {
  const RepairScreen({super.key, required this.store, required this.repair});
  final Store store;
  final Repair repair;

  Repair? get _current {
    for (final r in store.repairs) {
      if (r.number == repair.number) return r;
    }
    return null;
  }

  Future<void> _pay(BuildContext context, Repair r) async {
    final v = await askFields(
      context,
      'Balance ${money(r.balance)}',
      ['Amount paid now (K)'],
      types: [numberKeys],
    );
    if (v == null || !context.mounted) return;
    final amount = parseMoney(v[0]);
    if (amount == null || amount == 0 || amount > r.balance) {
      toast(context, 'Enter an amount up to ${money(r.balance)}');
      return;
    }
    store.payRepair(r, amount);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final r = _current;
        if (r == null) return const Scaffold();
        return Scaffold(
          appBar: AppBar(
            title: Text('Repair #${r.number}'),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => RepairForm(store: store, repair: r)),
                ),
              ),
              // Only the owner can delete, and never a job that has money on it.
              if (store.isOwner && r.payments.isEmpty)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    Navigator.pop(context);
                    store.deleteRepair(r);
                  },
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final s in repairStatuses)
                    ChoiceChip(
                      label: Text(s),
                      selected: r.status == s,
                      selectedColor: statusColor(s),
                      labelStyle: TextStyle(
                          color: r.status == s ? Colors.white : null),
                      checkmarkColor: Colors.white,
                      onSelected: (_) => store.setStatus(r, s),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (r.waitingTooLong)
                Card(
                  color: Palette.orangeTint,
                  child: ListTile(
                    leading:
                        const Icon(Icons.schedule, color: Palette.orange),
                    title: Text('Ready for '
                        '${DateTime.now().difference(r.readyAt!).inDays} days '
                        'and not collected'),
                    subtitle: const Text('Remind the customer below.'),
                  ),
                ),
              if (r.status == 'Ready')
                Card(
                  color: Palette.greenTint,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tell the customer it is ready',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                  backgroundColor: Palette.green),
                              onPressed: () => openWhatsApp(
                                  context, r.phone, readyMessage(store, r)),
                              icon: const Icon(Icons.chat),
                              label: const Text('WhatsApp'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => openSms(
                                  context, r.phone, readyMessage(store, r)),
                              icon: const Icon(Icons.sms),
                              label: const Text('SMS'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (r.balance > 0)
                FilledButton.tonal(
                  onPressed: () => _pay(context, r),
                  child: const Text('Record deposit or payment'),
                ),
              const SizedBox(height: 12),
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: SelectableText(repairDoc(store, r).text),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar:
              DocButtons(doc: () => repairDoc(store, r), phone: r.phone),
        );
      },
    );
  }
}
