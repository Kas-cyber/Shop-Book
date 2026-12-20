import 'package:flutter/material.dart';

import 'common.dart';
import 'models.dart';
import 'receipt.dart';
import 'repairs.dart';
import 'store.dart';

/// Search sales and repairs by IMEI, customer name or phone number.
class LookupScreen extends StatefulWidget {
  const LookupScreen({super.key, required this.store});
  final Store store;

  @override
  State<LookupScreen> createState() => _LookupScreenState();
}

class _LookupScreenState extends State<LookupScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final q = _q;
    final saleHits = q.length < 3
        ? <Sale>[]
        : store.sales
            .where((s) =>
                s.customer.toLowerCase().contains(q) ||
                s.phone.contains(q) ||
                s.lines.any((l) => l.imeis.any((i) => i.toLowerCase().contains(q))))
            .toList()
            .reversed
            .toList();
    final repairHits = q.length < 3
        ? <Repair>[]
        : store.repairs
            .where((r) =>
                r.customer.toLowerCase().contains(q) ||
                r.phone.contains(q) ||
                r.imei.toLowerCase().contains(q) ||
                r.device.toLowerCase().contains(q))
            .toList()
            .reversed
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: const InputDecoration(
            hintText: 'IMEI, customer name or phone',
            hintStyle: TextStyle(color: Colors.white70),
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
        ),
      ),
      body: q.length < 3
          ? const Center(child: Text('Type at least 3 characters'))
          : (saleHits.isEmpty && repairHits.isEmpty)
              ? const Center(child: Text('Nothing found'))
              : ListView(
                  children: [
                    for (final s in saleHits) _saleTile(context, s),
                    for (final r in repairHits) _repairTile(context, r),
                  ],
                ),
    );
  }

  Widget _saleTile(BuildContext context, Sale s) {
    final warranty = <Widget>[];
    for (final l in s.lines) {
      if (l.imeis.isEmpty && l.warrantyDays <= 0) continue;
      final ok = underWarranty(s.date, l.warrantyDays);
      warranty.add(Text(
        '${l.name}${l.imeis.isEmpty ? '' : ': ${l.imeis.join(', ')}'}',
      ));
      warranty.add(Text(
        warrantyText(s.date, l.warrantyDays),
        style: TextStyle(
            color: ok ? Palette.green : Palette.red,
            fontWeight: FontWeight.bold),
      ));
    }
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Palette.tealTint,
          child: Icon(Icons.receipt_long, color: Palette.teal),
        ),
        title: Text(
            '#${s.number} ${s.customer.isEmpty ? 'Cash customer' : s.customer}'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${shortDate(s.date)}  ${s.phone}'),
            ...warranty,
          ],
        ),
        trailing: Text(money(s.total)),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ReceiptScreen(store: widget.store, sale: s)),
        ),
      ),
    );
  }

  Widget _repairTile(BuildContext context, Repair r) {
    final collected = r.collectedAt;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Palette.orangeTint,
          child: Icon(Icons.build, color: statusColor(r.status)),
        ),
        title: Text('Repair #${r.number} ${r.customer}'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${r.device}  ${r.imei}'),
            Text('${r.fault} (${r.status})'),
            Text(
              collected == null
                  ? 'Repair warranty starts when collected'
                  : warrantyText(collected, r.warrantyDays),
              style: TextStyle(
                color: collected != null &&
                        underWarranty(collected, r.warrantyDays)
                    ? Palette.green
                    : Colors.grey.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        onTap: () => openRepair(context, widget.store, r),
      ),
    );
  }
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];

bool _inMonth(DateTime d, DateTime m) => d.year == m.year && d.month == m.month;

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.store});
  final Store store;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      );

  Widget _bar(String label, String value, double fraction, Color color) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 2),
            LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              color: color,
              backgroundColor: Colors.grey.shade200,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final m = _month;
    final now = DateTime.now();
    final isCurrent = _inMonth(now, m);

    final monthSales = s.sales.where((x) => _inMonth(x.date, m)).toList();
    final salesTotal = monthSales.fold<int>(0, (sum, x) => sum + x.total);
    final salesProfit = monthSales.fold<int>(0, (sum, x) => sum + x.profit);
    final repairsDone = s.repairs
        .where((r) => r.collectedAt != null && _inMonth(r.collectedAt!, m))
        .toList();
    final repairsTotal = repairsDone.fold<int>(0, (sum, r) => sum + r.total);
    final repairsProfit =
        repairsDone.fold<int>(0, (sum, r) => sum + r.total - r.partsCost);
    final monthExpenses = s.expenses.where((e) => _inMonth(e.date, m)).toList();
    final expensesTotal = monthExpenses.fold<int>(0, (sum, e) => sum + e.amount);
    final profit = salesProfit + repairsProfit - expensesTotal;

    // Sales per day of the month.
    final days = DateTime(m.year, m.month + 1, 0).day;
    final byDay = <int, int>{};
    for (final x in monthSales) {
      byDay[x.date.day] = (byDay[x.date.day] ?? 0) + x.total;
    }
    var maxDay = 1;
    for (final v in byDay.values) {
      if (v > maxDay) maxDay = v;
    }

    // Best sellers.
    final qty = <String, int>{};
    final revenue = <String, int>{};
    for (final x in monthSales) {
      for (final l in x.lines) {
        qty[l.name] = (qty[l.name] ?? 0) + l.quantity;
        revenue[l.name] = (revenue[l.name] ?? 0) + l.total;
      }
    }
    final best = qty.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topBest = best.take(5).toList();

    // Expenses by category.
    final cats = <String, int>{};
    for (final e in monthExpenses) {
      cats[e.category] = (cats[e.category] ?? 0) + e.amount;
    }
    final catList = cats.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Stock with no sales in the last 30 days.
    final cutoff = now.subtract(const Duration(days: 30));
    final recent = <String>{
      for (final x in s.sales.where((x) => x.date.isAfter(cutoff))) ...[
        for (final l in x.lines) l.productId
      ]
    };
    final slow = s.products
        .where((p) => p.quantity > 0 && !recent.contains(p.id))
        .toList();
    final tiedUp = slow.fold<int>(0, (sum, p) => sum + p.cost * p.quantity);

    return Scaffold(
      appBar: AppBar(title: const Text('Monthly report')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () =>
                    setState(() => _month = DateTime(m.year, m.month - 1)),
                icon: const Icon(Icons.chevron_left),
              ),
              Text('${_months[m.month - 1]} ${m.year}',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: isCurrent
                    ? null
                    : () =>
                        setState(() => _month = DateTime(m.year, m.month + 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Row(children: [
            Expanded(
              child: StatCard(
                label: 'Sales (incl. credit)',
                amount: salesTotal,
                icon: Icons.shopping_bag,
                color: Palette.teal,
                tint: Palette.tealTint,
              ),
            ),
            Expanded(
              child: StatCard(
                label: 'Repairs collected',
                amount: repairsTotal,
                icon: Icons.build,
                color: Palette.orange,
                tint: Palette.orangeTint,
              ),
            ),
          ]),
          Row(children: [
            Expanded(
              child: StatCard(
                label: 'Expenses',
                amount: expensesTotal,
                icon: Icons.money_off,
                color: Palette.red,
                tint: Palette.redTint,
              ),
            ),
            Expanded(
              child: StatCard(
                label: 'Profit',
                amount: profit,
                icon: Icons.trending_up,
                color: Palette.purple,
                tint: Palette.purpleTint,
              ),
            ),
          ]),
          _section(
            'Sales by day',
            Column(
              children: [
                SizedBox(
                  height: 90,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var d = 1; d <= days; d++)
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: (byDay[d] ?? 0) == 0
                                  ? 2
                                  : 90.0 * (byDay[d]! / maxDay),
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              color: (byDay[d] ?? 0) == 0
                                  ? Colors.grey.shade300
                                  : Palette.teal,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text('1'), Text('$days')],
                ),
              ],
            ),
          ),
          _section(
            'Best sellers',
            topBest.isEmpty
                ? const Text('No sales this month')
                : Column(
                    children: [
                      for (final e in topBest)
                        _bar(
                          '${e.key}  x${e.value}',
                          money(revenue[e.key] ?? 0),
                          e.value / topBest.first.value,
                          Palette.teal,
                        ),
                    ],
                  ),
          ),
          _section(
            'Expenses by type',
            catList.isEmpty
                ? const Text('No expenses this month')
                : Column(
                    children: [
                      for (final e in catList)
                        _bar(e.key, money(e.value), e.value / catList.first.value,
                            Palette.red),
                    ],
                  ),
          ),
          _section(
            'Not sold in the last 30 days',
            slow.isEmpty
                ? const Text('Everything in stock has sold recently')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${money(tiedUp)} of your money is sitting in these:',
                          style: const TextStyle(color: Palette.orange)),
                      const SizedBox(height: 4),
                      for (final p in slow)
                        Text('${p.name}: ${p.quantity} left '
                            '(${money(p.cost * p.quantity)} at cost)'),
                    ],
                  ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Profit = selling price minus what you paid for the goods sold, '
              'plus repair income minus parts cost, minus expenses.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
