import 'package:flutter/material.dart';

import 'biometric.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.store});
  final Store store;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  String _error = '';

  @override
  void initState() {
    super.initState();
    if (widget.store.fingerprintOn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fingerprint());
    }
  }

  Future<void> _fingerprint() async {
    final ok = await askFingerprint('Unlock Shop Book');
    if (!ok || !mounted) return;
    widget.store.unlockAsOwner();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _unlock() {
    final store = widget.store;
    final wait = store.waitTime;
    if (wait != null) {
      setState(() => _error = 'Too many tries. Wait ${wait.inSeconds + 1} seconds.');
      return;
    }
    if (store.tryPin(_pin.text.trim())) {
      Navigator.of(context).pop();
      return;
    }
    _pin.clear();
    setState(() => _error = store.waitTime != null
        ? 'Too many tries. Wait 30 seconds.'
        : 'Wrong PIN');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.tealDark,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const ShopLogo(size: 96),
              const SizedBox(height: 12),
              Text(
                widget.store.shopName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _pin,
                      autofocus: true,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 8,
                      decoration: const InputDecoration(
                          labelText: 'Enter PIN', counterText: ''),
                      onSubmitted: (_) => _unlock(),
                    ),
                    if (_error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(_error,
                            style: const TextStyle(color: Palette.red)),
                      ),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: _unlock, child: const Text('Unlock')),
                    if (widget.store.fingerprintOn)
                      TextButton.icon(
                        onPressed: _fingerprint,
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Use fingerprint or face (owner)'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for a new PIN twice. Returns the PIN, or null if cancelled or invalid.
Future<String?> askNewPin(BuildContext context, String title) async {
  var a = '';
  var b = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: const InputDecoration(
                labelText: 'New PIN (4 to 8 digits)', counterText: ''),
            onChanged: (v) => a = v,
          ),
          TextField(
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: const InputDecoration(
                labelText: 'Type it again', counterText: ''),
            onChanged: (v) => b = v,
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return null;
  if (!RegExp(r'^\d{4,8}$').hasMatch(a)) {
    toast(context, 'PIN must be 4 to 8 digits');
    return null;
  }
  if (a != b) {
    toast(context, 'The two PINs did not match');
    return null;
  }
  return a;
}

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key, required this.store});
  final Store store;

  Future<void> _setOwner(BuildContext context) async {
    final pin = await askNewPin(context, 'Owner PIN');
    if (pin == null) return;
    if (pin == store.staffPin) {
      if (context.mounted) toast(context, 'Owner and staff PIN must differ');
      return;
    }
    await store.setOwnerPin(pin);
    if (context.mounted) toast(context, 'Owner PIN saved');
  }

  Future<void> _setStaff(BuildContext context) async {
    final pin = await askNewPin(context, 'Staff PIN');
    if (pin == null) return;
    if (pin == store.ownerPin) {
      if (context.mounted) toast(context, 'Owner and staff PIN must differ');
      return;
    }
    await store.setStaffPin(pin);
    if (context.mounted) toast(context, 'Staff PIN saved');
  }

  Future<void> _toggleFingerprint(BuildContext context, bool on) async {
    if (!on) {
      await store.setFingerprint(false);
      return;
    }
    if (!await fingerprintAvailable()) {
      if (context.mounted) {
        toast(context, 'No fingerprint or Face ID is set up on this phone. Add one in the phone Settings first.');
      }
      return;
    }
    // Make the owner prove it works before it is switched on.
    if (!await askFingerprint('Confirm it is you')) return;
    await store.setFingerprint(true);
    if (context.mounted) toast(context, 'Biometric unlock is on');
  }

  Future<void> _removeOwner(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Turn off the PIN lock?'),
        content: const Text('Anyone holding the phone will see everything, '
            'including profit. The staff PIN is removed too.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Turn off')),
        ],
      ),
    );
    if (yes == true) await store.setOwnerPin(null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('PIN and staff access')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: Palette.tealTint,
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings,
                    color: Palette.tealDark),
                title: const Text('Owner PIN'),
                subtitle: Text(store.hasPin
                    ? 'Set. Owner sees everything.'
                    : 'Not set. The app opens without a PIN.'),
                trailing: FilledButton(
                  onPressed: () => _setOwner(context),
                  child: Text(store.hasPin ? 'Change' : 'Set'),
                ),
              ),
            ),
            if (store.hasPin) ...[
              Card(
                color: Palette.purpleTint,
                child: SwitchListTile(
                  secondary:
                      const Icon(Icons.fingerprint, color: Palette.purple),
                  title: const Text('Fingerprint or face unlock (owner)'),
                  subtitle: const Text('Any fingerprint or face saved on this phone '
                      'opens the app as owner. Turn on only if all saved '
                      'fingerprints and faces are yours.'),
                  value: store.fingerprintOn,
                  onChanged: (v) => _toggleFingerprint(context, v),
                ),
              ),
              Card(
                color: Palette.orangeTint,
                child: ListTile(
                  leading: const Icon(Icons.badge, color: Palette.orange),
                  title: const Text('Staff PIN'),
                  subtitle: Text(store.staffPin != null
                      ? 'Set. Staff can sell and take repairs.'
                      : 'Not set. Give one to your staff.'),
                  trailing: FilledButton(
                    onPressed: () => _setStaff(context),
                    child: Text(store.staffPin != null ? 'Change' : 'Set'),
                  ),
                ),
              ),
              if (store.staffPin != null)
                TextButton(
                  onPressed: () => store.setStaffPin(null),
                  child: const Text('Remove staff PIN'),
                ),
              TextButton(
                onPressed: () => _removeOwner(context),
                child: const Text('Turn off PIN lock'),
              ),
            ],
            const SizedBox(height: 12),
            const Text('Staff can: make sales, take repairs, record payments '
                'and look up IMEIs.\n\n'
                'Only the owner can: see profit and buying prices, edit stock, '
                'cancel sales, change repair prices, delete repairs, record '
                'expenses, see reports, back up and change settings.\n\n'
                'The app locks itself after 2 minutes in the background. Staff '
                'always use their PIN; fingerprint or face opens the owner view. '
                'After 5 wrong PINs it waits 30 seconds.\n\n'
                'This is a convenience lock for staff. If you forget the owner '
                'PIN, reinstall the app and restore your latest backup (the '
                'backup does not contain the PIN).'),
          ],
        ),
      ),
    );
  }
}

class ActivityLogScreen extends StatelessWidget {
  const ActivityLogScreen({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final entries = store.log.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Activity log')),
      body: entries.isEmpty
          ? const Center(child: Text('Cancelled sales and deleted repairs show here'))
          : ListView(
              children: [
                for (final e in entries)
                  ListTile(
                    leading: const Icon(Icons.history, color: Palette.orange),
                    title: Text(e.text),
                    subtitle: Text(
                        '${shortDate(e.date)} ${e.date.hour.toString().padLeft(2, '0')}:${e.date.minute.toString().padLeft(2, '0')}'),
                  ),
              ],
            ),
    );
  }
}
