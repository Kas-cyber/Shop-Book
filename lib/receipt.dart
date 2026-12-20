import 'package:flutter/material.dart';

import 'common.dart';
import 'documents.dart';
import 'models.dart';
import 'store.dart';

class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.store, required this.sale});
  final Store store;
  final Sale sale;

  Future<void> _cancel(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this sale?'),
        content: const Text('Stock will be put back. This is recorded in the '
            'activity log.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, cancel it'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    store.cancelSale(sale);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('#${sale.number}'),
        actions: [
          if (store.isOwner)
            IconButton(
              tooltip: 'Cancel sale',
              onPressed: () => _cancel(context),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: SelectableText(saleDoc(store, sale).text),
            ),
          ),
        ),
      ),
      bottomNavigationBar: DocButtons(
        doc: () => saleDoc(store, sale),
        phone: sale.phone,
      ),
    );
  }
}
