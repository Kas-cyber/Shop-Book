import 'package:flutter/material.dart';

import 'common.dart';
import 'screens.dart';
import 'security.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  runApp(ShopBookApp(store: store));
}

class ShopBookApp extends StatefulWidget {
  const ShopBookApp({super.key, required this.store});
  final Store store;

  @override
  State<ShopBookApp> createState() => _ShopBookAppState();
}

class _ShopBookAppState extends State<ShopBookApp>
    with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();
  DateTime? _pausedAt;
  bool _lockShown = false;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_showLockIfNeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showLockIfNeeded());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store.removeListener(_showLockIfNeeded);
    super.dispose();
  }

  /// Lock the app after 2 minutes away (so opening WhatsApp or the printer
  /// for a moment does not ask for the PIN again).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _pausedAt;
      _pausedAt = null;
      if (since != null &&
          DateTime.now().difference(since) > const Duration(minutes: 2)) {
        store.lock();
      }
    }
  }

  void _showLockIfNeeded() {
    final nav = _nav.currentState;
    if (nav == null || !store.locked || _lockShown) return;
    _lockShown = true;
    // Close any open screens first, so staff never land on an owner screen.
    nav.popUntil((route) => route.isFirst);
    nav
        .push(MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => PopScope(
            canPop: false,
            child: LockScreen(store: store),
          ),
        ))
        .then((_) => _lockShown = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _nav,
      title: 'Shop Book',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // While locked, the screen behind the PIN page stays empty.
      home: ListenableBuilder(
        listenable: store,
        builder: (context, _) => store.locked
            ? const Scaffold(backgroundColor: Palette.tealDark)
            : HomeScreen(store: store),
      ),
    );
  }
}
