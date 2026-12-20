import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'common.dart';
import 'models.dart';
import 'store.dart';

/// A receipt or invoice as plain lines, used on screen, in PDF and for copying.
class Doc {
  Doc(this.fileName, this.lines);
  final String fileName;
  final List<String> lines;

  String get text => lines.join('\n');

  Future<Uint8List> pdf() {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      build: (context) => [
        for (var i = 0; i < lines.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(
              lines[i],
              style: pw.TextStyle(
                fontSize: i == 0 ? 18 : 11,
                fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
      ],
    ));
    return doc.save();
  }
}

List<String> _header(Store store) => [
      store.shopName,
      if (store.shopAddress.isNotEmpty) store.shopAddress,
      if (store.shopPhone.isNotEmpty) 'Tel: ${store.shopPhone}',
      '',
    ];

List<String> _lineText(Sale sale, SaleLine l) => [
      '${l.quantity} x ${l.name} @ ${money(l.price)} = ${money(l.total)}',
      for (final imei in l.imeis) '    IMEI/Serial: $imei',
      if (l.warrantyDays > 0)
        '    Warranty: ${l.warrantyDays} days, until '
            '${shortDate(sale.date.add(Duration(days: l.warrantyDays)))}',
    ];

Doc saleDoc(Store store, Sale sale) {
  final title = sale.balance > 0 ? 'INVOICE' : 'RECEIPT';
  return Doc('${title.toLowerCase()}-${sale.number}.pdf', [
    ..._header(store),
    '$title #${sale.number}',
    'Date: ${shortDate(sale.date)}',
    if (sale.customer.isNotEmpty) 'Customer: ${sale.customer}',
    if (sale.phone.isNotEmpty) 'Phone: ${sale.phone}',
    '',
    for (final l in sale.lines) ..._lineText(sale, l),
    '',
    'Total: ${money(sale.total)}',
    'Paid: ${money(sale.paid)} (${sale.method})',
    if (sale.balance > 0) 'Balance due: ${money(sale.balance)}',
    '',
    'Thank you for your business!',
  ]);
}

Doc repairDoc(Store store, Repair r) => Doc('repair-${r.number}.pdf', [
      ..._header(store),
      'REPAIR INVOICE #${r.number}',
      'Date received: ${shortDate(r.date)}',
      'Status: ${r.status}',
      '',
      'Customer: ${r.customer}',
      'Phone: ${r.phone}',
      'Device: ${r.device}',
      if (r.imei.isNotEmpty) 'IMEI / serial: ${r.imei}',
      'Fault: ${r.fault}',
      if (r.condition.isNotEmpty) 'Condition and items left: ${r.condition}',
      '',
      'Charges:',
      for (final i in r.items) '${i.name}: ${money(i.price)}',
      '',
      'Total: ${money(r.total)}',
      'Paid: ${money(r.paid)}',
      'Balance due: ${money(r.balance)}',
      if (r.warrantyDays > 0)
        'Warranty: ${r.warrantyDays} days from collection, on this repair only.',
      '',
      'Customer signature: ______________________',
    ]);

String readyMessage(Store store, Repair r) =>
    'Hello ${r.customer}, your ${r.device} is ready for collection at '
    '${store.shopName}${store.shopAddress.isEmpty ? '' : ', ${store.shopAddress}'}. '
    '${r.balance > 0 ? 'Balance to pay: ${money(r.balance)}. ' : ''}'
    'Repair #${r.number}. Thank you!';

class DocButtons extends StatelessWidget {
  const DocButtons({super.key, required this.doc, this.phone = ''});
  final Doc Function() doc;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              onPressed: () {
                final d = doc();
                Printing.layoutPdf(name: d.fileName, onLayout: (_) => d.pdf());
              },
              icon: const Icon(Icons.print),
              label: const Text('Print'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final d = doc();
                final origin = shareOrigin(context);
                await Printing.sharePdf(
                    bytes: await d.pdf(),
                    filename: d.fileName,
                    bounds: origin);
              },
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Send PDF'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Palette.green),
              onPressed: () => openWhatsApp(context, phone, doc().text),
              icon: const Icon(Icons.chat),
              label: const Text('WhatsApp'),
            ),
            IconButton(
              tooltip: 'Copy text',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: doc().text));
                toast(context, 'Copied');
              },
              icon: const Icon(Icons.copy),
            ),
          ],
        ),
      ),
    );
  }
}
