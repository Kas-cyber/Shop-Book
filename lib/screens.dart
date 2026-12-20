import 'package:flutter/material.dart';

import 'backup.dart';
import 'common.dart';
import 'link.dart';
import 'models.dart';
import 'receipt.dart';
import 'repairs.dart';
import 'report.dart';
import 'security.dart';
import 'store.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final Store store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  DateTime _day = DateTime.now();
  Store get store => widget.store;

  void _go(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final owner = store.isOwner;
        const titles = ['Daily sales', 'Stock', 'Repairs', 'Debts', 'Receipts'];
        return Scaffold(
          appBar: AppBar(
            title: Text(titles[_tab]),
            actions: [
              IconButton(
                tooltip: 'Find by IMEI, name or phone',
                onPressed: () => _go(LookupScreen(store: store)),
                icon: const Icon(Icons.search),
              ),
              if (owner)
                IconButton(
                  tooltip: 'Monthly report',
                  onPressed: () => _go(ReportScreen(store: store)),
                  icon: const Icon(Icons.bar_chart),
                ),
              if (!owner)
                IconButton(
                  tooltip: 'Lock',
                  onPressed: store.lock,
                  icon: const Icon(Icons.lock),
                ),
              if (owner)
                PopupMenuButton<String>(
                  onSelected: _menu,
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'prices', child: Text('Repair price list')),
                    const PopupMenuItem(
                        value: 'shop', child: Text('Shop details')),
                    const PopupMenuItem(
                        value: 'backup', child: Text('Backup and restore')),
                    const PopupMenuItem(
                        value: 'link', child: Text('Link another phone')),
                    const PopupMenuItem(
                        value: 'security',
                        child: Text('PIN and staff access')),
                    const PopupMenuItem(
                        value: 'log', child: Text('Activity log')),
                    if (store.hasPin)
                      const PopupMenuItem(value: 'lock', child: Text('Lock app')),
                  ],
                ),
            ],
          ),
          body: [_today, _stock, _repairs, _debts, _receipts][_tab](),
          floatingActionButton: switch (_tab) {
            0 => FloatingActionButton.extended(
                onPressed: _newSale,
                icon: const Icon(Icons.point_of_sale),
                label: const Text('New sale'),
              ),
            1 when owner => FloatingActionButton.extended(
                onPressed: () => _editProduct(null),
                icon: const Icon(Icons.add),
                label: const Text('Add product'),
              ),
            2 => FloatingActionButton.extended(
                onPressed: () => openRepair(context, store, null),
                icon: const Icon(Icons.build),
                label: const Text('New repair'),
              ),
            _ => null,
          },
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.today), label: 'Today'),
              NavigationDestination(
                  icon: Icon(Icons.inventory_2), label: 'Stock'),
              NavigationDestination(icon: Icon(Icons.build), label: 'Repairs'),
              NavigationDestination(icon: Icon(Icons.people), label: 'Debts'),
              NavigationDestination(
                  icon: Icon(Icons.receipt_long), label: 'Receipts'),
            ],
          ),
        );
      },
    );
  }

  void _menu(String value) {
    switch (value) {
      case 'prices':
        _go(PriceListScreen(store: store));
      case 'shop':
        _editShop();
      case 'backup':
        _go(BackupScreen(store: store));
      case 'link':
        _go(LinkScreen(store: store));
      case 'security':
        _go(SecurityScreen(store: store));
      case 'log':
        _go(ActivityLogScreen(store: store));
      case 'lock':
        store.lock();
    }
  }

  Widget _empty(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      );

  Widget _card({
    required Color tint,
    required IconData icon,
    required Color color,
    required String title,
    Widget? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) =>
      Card(
        color: Colors.white,
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: tint,
            child: Icon(icon, color: color),
          ),
          title: Text(title),
          subtitle: subtitle,
          trailing: trailing,
          onTap: onTap,
        ),
      );

  Widget _header() => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Palette.tealDark, Palette.teal]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const ShopLogo(size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.shopName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold),
                  ),
                  Text(
                    sameDay(_day, DateTime.now())
                        ? 'Today, ${shortDate(_day)}'
                        : shortDate(_day),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _pickDay,
              icon: const Icon(Icons.calendar_month),
              label: const Text('Day'),
            ),
          ],
        ),
      );

  Widget _today() {
    final owner = store.isOwner;
    final low = store.products.where((p) => p.isLow).toList();
    final daySales = store.salesOn(_day);
    final hasData = store.sales.isNotEmpty ||
        store.repairs.isNotEmpty ||
        store.products.isNotEmpty;
    final backupDue = owner &&
        hasData &&
        (store.lastBackup == null ||
            DateTime.now().difference(store.lastBackup!).inDays >= 7);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 130),
      children: [
        _header(),
        if (backupDue)
          Card(
            color: Palette.orangeTint,
            child: ListTile(
              leading: const Icon(Icons.warning_amber, color: Palette.orange),
              title: const Text('Back up your records'),
              subtitle: const Text('No backup in the last 7 days.'),
              trailing: FilledButton(
                onPressed: () => _go(BackupScreen(store: store)),
                child: const Text('Back up'),
              ),
            ),
          ),
        Row(children: [
          Expanded(
            child: StatCard(
              label: 'Sales',
              amount: store.salesTotal(_day),
              icon: Icons.shopping_bag,
              color: Palette.teal,
              tint: Palette.tealTint,
            ),
          ),
          Expanded(
            child: StatCard(
              label: 'Money received',
              amount: store.cashOn(_day),
              icon: Icons.payments,
              color: Palette.blue,
              tint: Palette.blueTint,
            ),
          ),
        ]),
        Row(children: [
          Expanded(
            child: StatCard(
              label: 'Repairs collected',
              amount: store.repairsTotal(_day),
              icon: Icons.build,
              color: Palette.orange,
              tint: Palette.orangeTint,
            ),
          ),
          Expanded(
            child: owner
                ? StatCard(
                    label: 'Expenses',
                    amount: store.expensesTotal(_day),
                    icon: Icons.money_off,
                    color: Palette.red,
                    tint: Palette.redTint,
                  )
                : StatCard(
                    label: 'Customers owe you',
                    amount: store.totalOwed,
                    icon: Icons.people,
                    color: Palette.red,
                    tint: Palette.redTint,
                  ),
          ),
        ]),
        if (owner) ...[
          StatCard(
            label: 'Profit',
            amount: store.profitOn(_day),
            icon: Icons.trending_up,
            color: Palette.purple,
            tint: Palette.purpleTint,
            note: 'Selling price minus what you paid for the goods sold, '
                'plus repair income minus parts cost, minus expenses. Stock '
                'you bought is not a cost until you sell it.',
          ),
          StatCard(
            label: 'Customers owe you (all days)',
            amount: store.totalOwed,
            icon: Icons.people,
            color: Palette.red,
            tint: Palette.redTint,
          ),
          Padding(
            padding: const EdgeInsets.all(4),
            child: OutlinedButton.icon(
              onPressed: _newExpense,
              icon: const Icon(Icons.money_off),
              label: const Text('Record expense (today)'),
            ),
          ),
        ],
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text('Sales on this day',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        if (daySales.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('No sales recorded'),
          ),
        for (final s in daySales.reversed)
          _card(
            tint: Palette.tealTint,
            icon: Icons.shopping_bag,
            color: Palette.teal,
            title: s.lines.map((l) => '${l.quantity} x ${l.name}').join(', '),
            subtitle: Text(
                '${s.customer.isEmpty ? 'Cash customer' : s.customer}, ${s.method}'),
            trailing: Text(money(s.total)),
            onTap: () => _go(ReceiptScreen(store: store, sale: s)),
          ),
        if (owner)
          for (final e in store.expensesOn(_day).reversed)
            _card(
              tint: Palette.redTint,
              icon: Icons.money_off,
              color: Palette.red,
              title: e.description,
              subtitle: Text(e.category),
              trailing: Text(money(e.amount)),
            ),
        if (low.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 0),
            child: Text('Running low',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          for (final p in low)
            _card(
              tint: Palette.orangeTint,
              icon: Icons.warning_amber,
              color: Palette.orange,
              title: p.name,
              trailing: Text('${p.quantity} left'),
            ),
        ],
      ],
    );
  }

  Widget _stock() {
    final owner = store.isOwner;
    if (store.products.isEmpty) {
      return _empty(owner
          ? 'Add your first product'
          : 'No products yet. Ask the owner to add stock.');
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        for (final p in store.products)
          _card(
            tint: p.isLow ? Palette.redTint : Palette.tealTint,
            icon: p.trackImei ? Icons.smartphone : Icons.shopping_bag,
            color: p.isLow ? Palette.red : Palette.teal,
            title: p.name,
            subtitle: Text([
              if (owner) 'Buy ${money(p.cost)}',
              'Sell ${money(p.price)}',
              if (p.warrantyDays > 0) 'Warranty ${p.warrantyDays}d',
            ].join('   ')),
            trailing: Text(
              '${p.quantity} in stock',
              style: TextStyle(
                color: p.isLow ? Palette.red : null,
                fontWeight: p.isLow ? FontWeight.bold : null,
              ),
            ),
            onTap: owner ? () => _editProduct(p) : null,
          ),
      ],
    );
  }

  Widget _repairs() {
    if (store.repairs.isEmpty) return _empty('No repair jobs yet');
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        for (final r in store.repairs.reversed)
          _card(
            tint: Palette.orangeTint,
            icon: Icons.build,
            color: statusColor(r.status),
            title: '#${r.number}  ${r.customer} - ${r.device}',
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r.status}: ${r.fault}',
                    style: TextStyle(
                        color: statusColor(r.status),
                        fontWeight: FontWeight.w600)),
                if (r.waitingTooLong)
                  Text(
                    'Waiting ${DateTime.now().difference(r.readyAt!).inDays} days for collection',
                    style: const TextStyle(color: Palette.orange),
                  ),
              ],
            ),
            trailing: Text(money(r.total)),
            onTap: () => openRepair(context, store, r),
          ),
      ],
    );
  }

  Widget _debts() {
    final debts = store.debts;
    final repairDebts = store.repairDebts;
    final held = store.depositsHeld;
    if (debts.isEmpty && repairDebts.isEmpty && held.isEmpty) {
      return _empty('Nobody owes you money and no deposits are held');
    }
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
        );
    Widget remind(String phone, String message) => IconButton(
          tooltip: 'Remind on WhatsApp',
          icon: const Icon(Icons.chat, color: Palette.green),
          onPressed: () => openWhatsApp(context, phone, message),
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        if (debts.isNotEmpty) heading('Credit sales'),
        for (final s in debts)
          _card(
            tint: Palette.redTint,
            icon: Icons.person,
            color: Palette.red,
            title: s.customer,
            subtitle: Text('Receipt #${s.number}, ${shortDate(s.date)}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(money(s.balance),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                remind(
                  s.phone,
                  'Hello ${s.customer}, this is ${store.shopName}. Your '
                  'balance for receipt #${s.number} is ${money(s.balance)}. '
                  'Please pay when you can. Thank you.',
                ),
              ],
            ),
            onTap: () => _takePayment(s),
          ),
        if (repairDebts.isNotEmpty) heading('Repairs collected, balance due'),
        for (final r in repairDebts)
          _card(
            tint: Palette.redTint,
            icon: Icons.build,
            color: Palette.red,
            title: r.customer,
            subtitle: Text('Repair #${r.number}, ${r.device}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(money(r.balance),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                remind(
                  r.phone,
                  'Hello ${r.customer}, this is ${store.shopName}. Your '
                  'balance for repair #${r.number} is ${money(r.balance)}. '
                  'Thank you.',
                ),
              ],
            ),
            onTap: () => openRepair(context, store, r),
          ),
        if (held.isNotEmpty) heading('Deposits held (repairs not collected)'),
        for (final r in held)
          _card(
            tint: Palette.blueTint,
            icon: Icons.savings,
            color: Palette.blue,
            title: r.customer,
            subtitle: Text('Repair #${r.number}, ${r.device}, ${r.status}'),
            trailing: Text('${money(r.paid)} paid'),
            onTap: () => openRepair(context, store, r),
          ),
      ],
    );
  }

  Widget _receipts() {
    if (store.sales.isEmpty) return _empty('No sales yet');
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        for (final s in store.sales.reversed)
          _card(
            tint: s.balance > 0 ? Palette.orangeTint : Palette.greenTint,
            icon: Icons.receipt_long,
            color: s.balance > 0 ? Palette.orange : Palette.green,
            title:
                '#${s.number}  ${s.customer.isEmpty ? 'Cash customer' : s.customer}',
            subtitle: Text(s.balance > 0 ? 'Invoice (unpaid)' : 'Paid'),
            trailing: Text(money(s.total)),
            onTap: () => _go(ReceiptScreen(store: store, sale: s)),
          ),
      ],
    );
  }

  Future<void> _pickDay() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _editShop() async {
    final v = await askFields(
      context,
      'Shop details (shown on receipts)',
      ['Shop name', 'Phone number', 'Address'],
      initial: [store.shopName, store.shopPhone, store.shopAddress],
    );
    if (v == null || v[0].trim().isEmpty) return;
    store.setShop(v[0].trim(), v[1].trim(), v[2].trim());
  }

  Future<void> _editProduct(Product? p) async {
    var name = p?.name ?? '';
    var cost = p == null ? '' : (p.cost / 100).toStringAsFixed(2);
    var price = p == null ? '' : (p.price / 100).toStringAsFixed(2);
    var qty = p == null ? '' : '${p.quantity}';
    var lowAt = '${p?.lowAt ?? 5}';
    var warranty = '${p?.warrantyDays ?? 0}';
    var track = p?.trackImei ?? false;

    Widget field(String label, String value, void Function(String) set,
            {TextInputType? type}) =>
        TextFormField(
          initialValue: value,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
          onChanged: set,
        );

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(p == null ? 'Add product' : 'Edit product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                field('Name', name, (v) => name = v),
                field('Buying price (K)', cost, (v) => cost = v,
                    type: numberKeys),
                field('Selling price (K)', price, (v) => price = v,
                    type: numberKeys),
                field('Quantity in stock', qty, (v) => qty = v,
                    type: TextInputType.number),
                field('Warn me when down to', lowAt, (v) => lowAt = v,
                    type: TextInputType.number),
                field('Warranty to give customer (days, 0 = none)', warranty,
                    (v) => warranty = v,
                    type: TextInputType.number),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Has IMEI / serial number'),
                  subtitle: const Text('Asks for it at every sale'),
                  value: track,
                  onChanged: (v) => setLocal(() => track = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final costN = parseMoney(cost);
    final priceN = parseMoney(price);
    final qtyN = int.tryParse(qty.trim());
    final lowN = int.tryParse(lowAt.trim());
    final warrantyN = int.tryParse(warranty.trim());
    if (name.trim().isEmpty ||
        costN == null ||
        priceN == null ||
        qtyN == null ||
        qtyN < 0 ||
        lowN == null ||
        warrantyN == null ||
        warrantyN < 0) {
      toast(context, 'Not saved: please fill in every field correctly');
      return;
    }
    store.saveProduct(Product(
      id: p?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      cost: costN,
      price: priceN,
      quantity: qtyN,
      lowAt: lowN,
      trackImei: track,
      warrantyDays: warrantyN,
    ));
  }

  Future<void> _newExpense() async {
    var description = '';
    var amount = '';
    var category = expenseCategories.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Record expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  decoration:
                      const InputDecoration(labelText: 'What was it for?'),
                  onChanged: (v) => description = v,
                ),
                TextFormField(
                  keyboardType: numberKeys,
                  decoration: const InputDecoration(labelText: 'Amount (K)'),
                  onChanged: (v) => amount = v,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final c in expenseCategories)
                      ChoiceChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (_) => setLocal(() => category = c),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final value = parseMoney(amount);
    if (description.trim().isEmpty || value == null || value == 0) {
      toast(context, 'Not saved: enter a description and amount');
      return;
    }
    store.addExpense(description.trim(), value, category);
  }

  Future<void> _takePayment(Sale s) async {
    final v = await askFields(
      context,
      '${s.customer} owes ${money(s.balance)}',
      ['Amount paid now (K)'],
      types: [numberKeys],
    );
    if (v == null || !mounted) return;
    final amount = parseMoney(v[0]);
    if (amount == null || amount == 0 || amount > s.balance) {
      toast(context, 'Enter an amount up to ${money(s.balance)}');
      return;
    }
    store.addPayment(s, amount);
  }

  Future<void> _newSale() async {
    final sale = await Navigator.push<Sale>(
      context,
      MaterialPageRoute(builder: (_) => SaleScreen(store: store)),
    );
    if (sale != null && mounted) _go(ReceiptScreen(store: store, sale: sale));
  }
}

class SaleScreen extends StatefulWidget {
  const SaleScreen({super.key, required this.store});
  final Store store;

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  final _cart = <String, int>{};
  String _q = '';

  int get _total => widget.store.products
      .fold<int>(0, (sum, p) => sum + p.price * (_cart[p.id] ?? 0));

  void _change(Product p, int by) {
    final next = (_cart[p.id] ?? 0) + by;
    if (next < 0 || next > p.quantity) return;
    setState(() {
      if (next == 0) {
        _cart.remove(p.id);
      } else {
        _cart[p.id] = next;
      }
    });
  }

  /// One IMEI per unit for products that track them. Null if cancelled or
  /// something is wrong.
  Future<Map<String, List<String>>?> _askImeis() async {
    final result = <String, List<String>>{};
    final labels = <String>[];
    final owners = <Product>[];
    for (final p in widget.store.products) {
      final n = _cart[p.id] ?? 0;
      if (!p.trackImei || n == 0) continue;
      for (var i = 1; i <= n; i++) {
        labels.add('IMEI / serial - ${p.name} ($i of $n)');
        owners.add(p);
      }
    }
    if (labels.isEmpty) return result;
    final v = await askFields(context, 'Enter IMEI numbers', labels);
    if (v == null || !mounted) return null;
    final seen = <String>{};
    for (var i = 0; i < v.length; i++) {
      final imei = v[i].trim();
      if (imei.length < 6) {
        toast(context, 'IMEI for ${owners[i].name} is missing or too short');
        return null;
      }
      final dup = widget.store.saleWithImei(imei);
      if (dup != null) {
        toast(context, '$imei was already sold on receipt #${dup.number}');
        return null;
      }
      if (!seen.add(imei.toLowerCase())) {
        toast(context, '$imei was typed twice');
        return null;
      }
      (result[owners[i].id] ??= []).add(imei);
    }
    return result;
  }

  Future<void> _finish() async {
    final imeis = await _askImeis();
    if (imeis == null || !mounted) return;
    final total = _total;
    final v = await askFields(
      context,
      'Total ${money(total)}',
      [
        'Customer name (needed for credit)',
        'Customer phone',
        'Amount paid now (K)',
        'Paid by (Cash, Airtel Money, MTN MoMo, Card)',
      ],
      initial: ['', '', (total / 100).toStringAsFixed(2), 'Cash'],
      types: [null, TextInputType.phone, numberKeys, null],
    );
    if (v == null || !mounted) return;
    final name = v[0].trim();
    final phone = v[1].trim();
    final paid = parseMoney(v[2]);
    if (paid == null || paid > total) {
      toast(context, 'Paid amount must be between K0 and ${money(total)}');
      return;
    }
    if (paid < total && name.isEmpty) {
      toast(context, 'Enter the customer name for a credit sale');
      return;
    }
    if (imeis.isNotEmpty && name.isEmpty && phone.isEmpty) {
      toast(context, 'Enter the customer name or phone for the warranty');
      return;
    }
    Navigator.pop(
      context,
      widget.store.recordSale(_cart, name, paid,
          phone: phone, method: v[3].trim(), imeis: imeis),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.store.products
        .where((p) => p.name.toLowerCase().contains(_q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('New sale')),
      body: widget.store.products.isEmpty
          ? const Center(child: Text('Add products in the Stock tab first'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search products',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        setState(() => _q = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final p in products)
                        Card(
                          color: (_cart[p.id] ?? 0) > 0
                              ? Palette.tealTint
                              : Colors.white,
                          margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                          child: ListTile(
                            title: Text(p.name),
                            subtitle: Text(
                                '${money(p.price)}, ${p.quantity} in stock'
                                '${p.trackImei ? ', IMEI needed' : ''}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () => _change(p, -1),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${_cart[p.id] ?? 0}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                IconButton(
                                  onPressed: () => _change(p, 1),
                                  icon: const Icon(
                                    Icons.add_circle,
                                    color: Palette.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: _cart.isEmpty ? null : _finish,
            child: Text('Finish sale  ${money(_total)}'),
          ),
        ),
      ),
    );
  }
}
