import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'common.dart';
import 'store.dart';
import 'transfer.dart';

/// Copy everything from one phone to another using QR codes.
class LinkScreen extends StatelessWidget {
  const LinkScreen({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Link another phone')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Copy all your records to a second phone with no internet. '
            'It is a one-time copy: the second phone gets a snapshot, and '
            'the two phones are not kept in sync afterwards.',
          ),
          const SizedBox(height: 16),
          Card(
            color: Palette.tealTint,
            child: ListTile(
              leading: const Icon(Icons.qr_code, color: Palette.tealDark),
              title: const Text('1. Send from this phone'),
              subtitle: const Text('Shows a moving series of QR codes.'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => SendByQrScreen(store: store)),
              ),
            ),
          ),
          Card(
            color: Palette.orangeTint,
            child: ListTile(
              leading: const Icon(Icons.qr_code_scanner, color: Palette.orange),
              title: const Text('2. Receive on this phone'),
              subtitle: const Text(
                  'Scans the codes from the other phone. This REPLACES '
                  'everything on this phone.'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ReceiveByQrScreen(store: store)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'How to: install the app on the second phone, open this screen on '
            'both, choose Send on the old phone and Receive on the new one, '
            'and hold the new phone steady in front of the codes until the '
            'bar is full.\n\n'
            'The codes contain your sales and stock, so do this in private. '
            'PINs are not copied; set them again on the new phone.',
          ),
        ],
      ),
    );
  }
}

class SendByQrScreen extends StatefulWidget {
  const SendByQrScreen({super.key, required this.store});
  final Store store;

  @override
  State<SendByQrScreen> createState() => _SendByQrScreenState();
}

class _SendByQrScreenState extends State<SendByQrScreen> {
  late final List<String> _frames = encodeTransfer(widget.store.exportJson());
  int _index = 0;
  int _ms = 700;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: _ms), (_) {
      if (mounted) setState(() => _index = (_index + 1) % _frames.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width - 32;
    final seconds = (_frames.length * _ms / 1000).ceil();
    final time = seconds < 90 ? '$seconds seconds' : '${(seconds / 60).ceil()} minutes';
    // Over about 5 minutes per round, a backup file is the better way.
    final tooBig = seconds > 300;
    return Scaffold(
      appBar: AppBar(title: const Text('Send to another phone')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: QrImageView(
              data: _frames[_index],
              errorCorrectionLevel: QrErrorCorrectLevel.L,
              backgroundColor: Colors.white,
              size: size,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Code ${_index + 1} of ${_frames.length}. One full round takes '
            'about $time. Keep this screen on, with brightness '
            'turned up, until the other phone is done. If the screen '
            'turns off, touch it and the codes carry on.',
            textAlign: TextAlign.center,
          ),
          if (tooBig)
            const Card(
              color: Palette.orangeTint,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('You have a lot of records, so this will be slow. '
                    'It is easier to use Backup and restore: back up on this '
                    'phone, send the file to the other phone by WhatsApp, '
                    'then restore it there.'),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final option in [(400, 'Fast'), (700, 'Normal'), (1100, 'Slow')])
                ChoiceChip(
                  label: Text(option.$2),
                  selected: _ms == option.$1,
                  onSelected: (_) {
                    setState(() => _ms = option.$1);
                    _start();
                  },
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'If the other phone struggles to read the codes, choose Slow.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class ReceiveByQrScreen extends StatefulWidget {
  const ReceiveByQrScreen({super.key, required this.store});
  final Store store;

  @override
  State<ReceiveByQrScreen> createState() => _ReceiveByQrScreenState();
}

class _ReceiveByQrScreenState extends State<ReceiveByQrScreen> {
  var _rx = TransferReceiver();
  bool _busy = false;

  void _onDetect(BarcodeCapture capture) {
    if (_busy) return;
    var valid = false;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && _rx.add(raw)) valid = true;
    }
    if (valid) setState(() {});
    if (_rx.done) _finish();
  }

  Future<void> _finish() async {
    _busy = true;
    String json;
    String summary;
    try {
      json = _rx.json;
      final data = jsonDecode(json) as Map<String, dynamic>;
      summary = '${(data['products'] as List).length} products, '
          '${(data['sales'] as List).length} sales, '
          '${(data['repairs'] as List? ?? []).length} repairs';
    } catch (_) {
      if (!mounted) return;
      toast(context, 'The data was damaged. Starting again.');
      setState(() {
        _rx = TransferReceiver();
        _busy = false;
      });
      return;
    }
    if (!mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Replace everything on this phone?'),
        content: Text('Received: $summary.\n\nAll sales, stock and repairs '
            'now on this phone will be replaced.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (yes != true) {
      setState(() {
        _rx = TransferReceiver();
        _busy = false;
      });
      return;
    }
    try {
      await widget.store.restore(json, source: 'Copied from another phone');
      if (!mounted) return;
      toast(context, 'Done. $summary copied.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      toast(context, 'Could not copy. Nothing was changed. ($e)');
      setState(() {
        _rx = TransferReceiver();
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _rx.total;
    return Scaffold(
      appBar: AppBar(title: const Text('Receive from another phone')),
      body: Column(
        children: [
          Expanded(child: MobileScanner(onDetect: _onDetect)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: total == 0 ? 0 : _rx.received / total,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 8),
                Text(total == 0
                    ? 'Point the camera at the codes on the other phone.'
                    : 'Received ${_rx.received} of $total codes. Keep '
                        'steady until the bar is full.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
