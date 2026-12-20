import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'common.dart';
import 'models.dart';
import 'store.dart';

class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key, required this.store});
  final Store store;

  Future<void> _backup(BuildContext context) async {
    final origin = shareOrigin(context);
    try {
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final name = 'shop-book-backup-${now.year}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}.json';
      final file = File('${dir.path}/$name');
      await file.writeAsString(store.exportJson());
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        sharePositionOrigin: origin,
        subject: 'Shop Book backup',
        text: 'Shop Book backup. Keep this file safe.',
      );
      await store.markBackup();
    } catch (e) {
      if (context.mounted) toast(context, 'Backup failed: $e');
    }
  }

  Future<void> _restore(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore from a backup?'),
        content: const Text('This REPLACES all sales, stock, repairs and '
            'settings on this phone with what is in the backup file.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Choose file')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      // file_picker 13: static call, bytes are read from the picked file.
      final file = await FilePicker.pickFile();
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await store.restore(utf8.decode(bytes));
      if (context.mounted) toast(context, 'Backup restored');
    } catch (e) {
      if (context.mounted) {
        toast(context, 'Could not restore. Nothing was changed. ($e)');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final last = store.lastBackup;
        final old = last == null || DateTime.now().difference(last).inDays >= 7;
        return Scaffold(
          appBar: AppBar(title: const Text('Backup and restore')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: old ? Palette.orangeTint : Palette.greenTint,
                child: ListTile(
                  leading: Icon(old ? Icons.warning_amber : Icons.verified,
                      color: old ? Palette.orange : Palette.green),
                  title: Text(last == null
                      ? 'You have never backed up'
                      : 'Last backup: ${shortDate(last)}'),
                  subtitle: Text(old
                      ? 'Back up now. If this phone is lost, so are your records.'
                      : 'Good. Back up again every week.'),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _backup(context),
                icon: const Icon(Icons.cloud_upload),
                label: const Text('Back up now'),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Send the file to your WhatsApp, Gmail or Google '
                    'Drive so it is not only on this phone.'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _restore(context),
                icon: const Icon(Icons.cloud_download),
                label: const Text('Restore from a backup file'),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Use this on a new phone. The file has all sales, '
                    'stock, repairs and prices, but not your PINs.'),
              ),
            ],
          ),
        );
      },
    );
  }
}
