import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Holds all shop data and saves it on the phone. Works offline.
class Store extends ChangeNotifier {
  static const _key = 'shop_book_v1';
  static const _ownerKey = 'owner_pin';
  static const _staffKey = 'staff_pin';
  static const _backupKey = 'last_backup';
  static const _bioKey = 'fingerprint';

  final products = <Product>[];
  final sales = <Sale>[];
  final expenses = <Expense>[];
  final repairs = <Repair>[];
  final priceList = <PriceItem>[];
  final log = <LogEntry>[];
  String shopName = 'My Gadget Shop';
  String shopPhone = '';
  String shopAddress = '';
  int _nextNumber = 1;

  // PINs and backup date live outside the backup file on purpose.
  String? ownerPin;
  String? staffPin;
  DateTime? lastBackup;
  bool fingerprintOn = false;
  bool locked = false;
  bool isOwner = true;
  int _failedTries = 0;
  DateTime? _waitUntil;

  bool get hasPin => ownerPin != null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) _read(jsonDecode(raw) as Map<String, dynamic>);
    ownerPin = prefs.getString(_ownerKey);
    staffPin = prefs.getString(_staffKey);
    final backup = prefs.getString(_backupKey);
    if (backup != null) lastBackup = DateTime.tryParse(backup);
    fingerprintOn = ownerPin != null && (prefs.getBool(_bioKey) ?? false);
    locked = ownerPin != null;
    isOwner = ownerPin == null;
  }

  void _read(Map<String, dynamic> data) {
    products.addAll([for (final p in data['products']) Product.fromJson(p)]);
    sales.addAll([for (final s in data['sales']) Sale.fromJson(s)]);
    expenses.addAll([for (final e in data['expenses']) Expense.fromJson(e)]);
    repairs.addAll([for (final r in data['repairs'] ?? []) Repair.fromJson(r)]);
    priceList
        .addAll([for (final i in data['priceList'] ?? []) PriceItem.fromJson(i)]);
    log.addAll([for (final l in data['log'] ?? []) LogEntry.fromJson(l)]);
    shopName = data['shopName'] ?? shopName;
    shopPhone = data['shopPhone'] ?? '';
    shopAddress = data['shopAddress'] ?? '';
    _nextNumber = data['nextNumber'];
  }

  Map<String, dynamic> _data() => {
        'app': 'shop_book',
        'products': products.map((p) => p.toJson()).toList(),
        'sales': sales.map((s) => s.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'repairs': repairs.map((r) => r.toJson()).toList(),
        'priceList': priceList.map((i) => i.toJson()).toList(),
        'log': log.map((l) => l.toJson()).toList(),
        'shopName': shopName,
        'shopPhone': shopPhone,
        'shopAddress': shopAddress,
        'nextNumber': _nextNumber,
      };

  Future<void> _changed() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_data()));
  }

  // ---- Backup ----

  String exportJson() => jsonEncode(_data());

  Future<void> markBackup() async {
    lastBackup = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_backupKey, lastBackup!.toIso8601String());
    notifyListeners();
  }

  /// Replaces everything with the backup. Throws if the file is not valid;
  /// in that case nothing is changed.
  Future<void> restore(String raw,
      {String source = 'Backup restored'}) async {
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        data['products'] == null ||
        data['sales'] == null ||
        data['expenses'] == null ||
        data['nextNumber'] == null) {
      throw const FormatException('This is not a Shop Book backup file');
    }
    final copy = Store().._read(data);
    products
      ..clear()
      ..addAll(copy.products);
    sales
      ..clear()
      ..addAll(copy.sales);
    expenses
      ..clear()
      ..addAll(copy.expenses);
    repairs
      ..clear()
      ..addAll(copy.repairs);
    priceList
      ..clear()
      ..addAll(copy.priceList);
    log
      ..clear()
      ..addAll(copy.log);
    shopName = copy.shopName;
    shopPhone = copy.shopPhone;
    shopAddress = copy.shopAddress;
    _nextNumber = copy._nextNumber;
    addLog(source);
    await _changed();
  }

  // ---- PIN lock ----

  Duration? get waitTime {
    final until = _waitUntil;
    if (until == null) return null;
    final left = until.difference(DateTime.now());
    return left.isNegative ? null : left;
  }

  /// Returns true and unlocks if the PIN is right.
  bool tryPin(String pin) {
    if (waitTime != null) return false;
    if (pin == ownerPin || (staffPin != null && pin == staffPin)) {
      isOwner = pin == ownerPin;
      locked = false;
      _failedTries = 0;
      notifyListeners();
      return true;
    }
    _failedTries++;
    if (_failedTries >= 5) {
      _failedTries = 0;
      _waitUntil = DateTime.now().add(const Duration(seconds: 30));
    }
    return false;
  }

  /// Used after the owner's fingerprint is accepted.
  void unlockAsOwner() {
    isOwner = true;
    locked = false;
    _failedTries = 0;
    notifyListeners();
  }

  Future<void> setFingerprint(bool on) async {
    fingerprintOn = on && hasPin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bioKey, fingerprintOn);
    notifyListeners();
  }

  void lock() {
    if (!hasPin) return;
    locked = true;
    notifyListeners();
  }

  Future<void> setOwnerPin(String? pin) async {
    ownerPin = pin;
    if (pin == null) {
      staffPin = null;
      fingerprintOn = false;
    }
    isOwner = true;
    final prefs = await SharedPreferences.getInstance();
    if (pin == null) {
      await prefs.remove(_ownerKey);
      await prefs.remove(_staffKey);
      await prefs.remove(_bioKey);
    } else {
      await prefs.setString(_ownerKey, pin);
    }
    notifyListeners();
  }

  Future<void> setStaffPin(String? pin) async {
    staffPin = pin;
    final prefs = await SharedPreferences.getInstance();
    if (pin == null) {
      await prefs.remove(_staffKey);
    } else {
      await prefs.setString(_staffKey, pin);
    }
    notifyListeners();
  }

  void addLog(String text) {
    log.add(LogEntry(text, DateTime.now()));
    if (log.length > 300) log.removeAt(0);
  }

  // ---- Stock ----

  void saveProduct(Product product) {
    final i = products.indexWhere((p) => p.id == product.id);
    if (i < 0) {
      products.add(product);
    } else {
      products[i] = product;
    }
    _changed();
  }

  // ---- Sales ----

  /// [cart] maps product id to quantity. [paidNow] is in ngwee.
  /// [imeis] maps product id to one IMEI per unit sold.
  Sale recordSale(
    Map<String, int> cart,
    String customer,
    int paidNow, {
    String phone = '',
    String method = 'Cash',
    Map<String, List<String>> imeis = const {},
  }) {
    final lines = <SaleLine>[];
    for (final entry in cart.entries) {
      final product = products.firstWhere((p) => p.id == entry.key);
      lines.add(SaleLine(
        productId: product.id,
        name: product.name,
        quantity: entry.value,
        price: product.price,
        cost: product.cost,
        imeis: imeis[product.id] ?? const [],
        warrantyDays: product.warrantyDays,
      ));
      product.quantity -= entry.value;
    }
    final now = DateTime.now();
    final sale = Sale(
      number: _nextNumber++,
      date: now,
      customer: customer,
      phone: phone,
      method: method,
      lines: lines,
      payments: [if (paidNow > 0) Payment(paidNow, now)],
    );
    sales.add(sale);
    _changed();
    return sale;
  }

  /// The sale that already contains this IMEI, if any.
  Sale? saleWithImei(String imei) {
    final wanted = imei.trim().toLowerCase();
    for (final s in sales) {
      for (final l in s.lines) {
        if (l.imeis.any((i) => i.toLowerCase() == wanted)) return s;
      }
    }
    return null;
  }

  /// Removes a sale entered by mistake and puts the stock back.
  void cancelSale(Sale sale) {
    if (!sales.remove(sale)) return;
    for (final line in sale.lines) {
      for (final p in products.where((p) => p.id == line.productId)) {
        p.quantity += line.quantity;
      }
    }
    addLog('Receipt #${sale.number} cancelled (${money(sale.total)}, '
        '${sale.customer.isEmpty ? 'cash customer' : sale.customer})');
    _changed();
  }

  void addPayment(Sale sale, int amount) {
    if (amount <= 0 || amount > sale.balance) return;
    sale.payments.add(Payment(amount, DateTime.now()));
    _changed();
  }

  void addExpense(String description, int amount, String category) {
    expenses.add(Expense(description, amount, DateTime.now(),
        category: category));
    _changed();
  }

  List<Sale> salesOn(DateTime day) =>
      sales.where((s) => sameDay(s.date, day)).toList();

  List<Expense> expensesOn(DateTime day) =>
      expenses.where((e) => sameDay(e.date, day)).toList();

  /// Repairs count as income on the day the customer collects the device.
  List<Repair> collectedOn(DateTime day) => repairs
      .where((r) => r.collectedAt != null && sameDay(r.collectedAt!, day))
      .toList();

  int salesTotal(DateTime day) =>
      salesOn(day).fold<int>(0, (sum, s) => sum + s.total);

  int repairsTotal(DateTime day) =>
      collectedOn(day).fold<int>(0, (sum, r) => sum + r.total);

  int expensesTotal(DateTime day) =>
      expensesOn(day).fold<int>(0, (sum, e) => sum + e.amount);

  /// Money received that day, including repair deposits.
  int cashOn(DateTime day) => [
        ...sales.expand((s) => s.payments),
        ...repairs.expand((r) => r.payments),
      ].where((p) => sameDay(p.date, day)).fold<int>(0, (sum, p) => sum + p.amount);

  int profitOn(DateTime day) =>
      salesOn(day).fold<int>(0, (sum, s) => sum + s.profit) +
      collectedOn(day).fold<int>(0, (sum, r) => sum + r.total - r.partsCost) -
      expensesTotal(day);

  List<Sale> get debts => sales.where((s) => s.balance > 0).toList();

  List<Repair> get repairDebts => repairs
      .where((r) => r.status == 'Collected' && r.balance > 0)
      .toList();

  /// Deposits paid on repairs the customer has not collected yet.
  List<Repair> get depositsHeld => repairs
      .where((r) => r.status != 'Collected' && r.paid > 0)
      .toList();

  int get totalOwed =>
      debts.fold<int>(0, (sum, s) => sum + s.balance) +
      repairDebts.fold<int>(0, (sum, r) => sum + r.balance);

  // ---- Repairs ----

  Repair newRepair() => Repair(number: _nextNumber, date: DateTime.now());

  void saveRepair(Repair repair) {
    final i = repairs.indexWhere((r) => r.number == repair.number);
    if (i < 0) {
      repairs.add(repair);
      _nextNumber++;
    } else {
      repairs[i] = repair;
    }
    _changed();
  }

  void deleteRepair(Repair repair) {
    repairs.remove(repair);
    addLog('Repair #${repair.number} deleted (${repair.customer}, '
        '${repair.device})');
    _changed();
  }

  void payRepair(Repair repair, int amount) {
    if (amount <= 0 || amount > repair.balance) return;
    repair.payments.add(Payment(amount, DateTime.now()));
    _changed();
  }

  void setStatus(Repair repair, String status) {
    repair.status = status;
    repair.readyAt = status == 'Ready' ? DateTime.now() : null;
    repair.collectedAt =
        status == 'Collected' ? (repair.collectedAt ?? DateTime.now()) : null;
    _changed();
  }

  /// Pass index -1 to add, or null as the item to delete.
  void setPrice(int index, PriceItem? item) {
    if (index < 0) {
      if (item != null) priceList.add(item);
    } else if (item == null) {
      priceList.removeAt(index);
    } else {
      priceList[index] = item;
    }
    _changed();
  }

  void setShop(String name, String phone, String address) {
    shopName = name;
    shopPhone = phone;
    shopAddress = address;
    _changed();
  }
}
