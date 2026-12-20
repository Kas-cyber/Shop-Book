// All money is stored as whole ngwee (int) to avoid rounding errors.

String money(int ngwee) {
  final sign = ngwee < 0 ? '-' : '';
  final value = ngwee.abs();
  return '${sign}K${value ~/ 100}.${(value % 100).toString().padLeft(2, '0')}';
}

/// Returns null if the text is not a valid amount of zero or more.
int? parseMoney(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', ''));
  if (value == null || !value.isFinite || value < 0) return null;
  return (value * 100).round();
}

String shortDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const expenseCategories = [
  'Rent',
  'Transport',
  'Airtime',
  'Salaries',
  'Electricity',
  'Other',
];

/// e.g. "Under warranty until 19/1/2027 (30 days left)".
String warrantyText(DateTime from, int days) {
  if (days <= 0) return 'No warranty';
  final end = from.add(Duration(days: days));
  final now = DateTime.now();
  if (now.isAfter(end)) return 'Warranty ended ${shortDate(end)}';
  return 'Under warranty until ${shortDate(end)} '
      '(${end.difference(now).inDays + 1} days left)';
}

bool underWarranty(DateTime from, int days) =>
    days > 0 && DateTime.now().isBefore(from.add(Duration(days: days)));

class Product {
  Product({
    required this.id,
    required this.name,
    required this.cost,
    required this.price,
    required this.quantity,
    this.lowAt = 5,
    this.trackImei = false,
    this.warrantyDays = 0,
  });

  final String id;
  String name;
  int cost;
  int price;
  int quantity;
  int lowAt;
  bool trackImei;
  int warrantyDays;

  bool get isLow => quantity <= lowAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cost': cost,
        'price': price,
        'quantity': quantity,
        'lowAt': lowAt,
        'trackImei': trackImei,
        'warrantyDays': warrantyDays,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'],
        name: j['name'],
        cost: j['cost'],
        price: j['price'],
        quantity: j['quantity'],
        lowAt: j['lowAt'],
        trackImei: j['trackImei'] ?? false,
        warrantyDays: j['warrantyDays'] ?? 0,
      );
}

class SaleLine {
  SaleLine({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.price,
    required this.cost,
    this.imeis = const [],
    this.warrantyDays = 0,
  });

  final String productId;
  final String name;
  final int quantity;
  final int price;
  final int cost;
  final List<String> imeis;
  final int warrantyDays;

  int get total => price * quantity;
  int get profit => (price - cost) * quantity;

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'quantity': quantity,
        'price': price,
        'cost': cost,
        'imeis': imeis,
        'warrantyDays': warrantyDays,
      };

  factory SaleLine.fromJson(Map<String, dynamic> j) => SaleLine(
        productId: j['productId'],
        name: j['name'],
        quantity: j['quantity'],
        price: j['price'],
        cost: j['cost'],
        imeis: [for (final i in j['imeis'] ?? []) i as String],
        warrantyDays: j['warrantyDays'] ?? 0,
      );
}

class Payment {
  Payment(this.amount, this.date);
  final int amount;
  final DateTime date;

  Map<String, dynamic> toJson() =>
      {'amount': amount, 'date': date.toIso8601String()};

  factory Payment.fromJson(Map<String, dynamic> j) =>
      Payment(j['amount'], DateTime.parse(j['date']));
}

class Sale {
  Sale({
    required this.number,
    required this.date,
    required this.customer,
    required this.lines,
    required this.payments,
    this.phone = '',
    this.method = 'Cash',
  });

  final int number;
  final DateTime date;
  final String customer;
  final String phone;
  final String method;
  final List<SaleLine> lines;
  final List<Payment> payments;

  int get total => lines.fold<int>(0, (sum, l) => sum + l.total);
  int get profit => lines.fold<int>(0, (sum, l) => sum + l.profit);
  int get paid => payments.fold<int>(0, (sum, p) => sum + p.amount);
  int get balance => total - paid;

  Map<String, dynamic> toJson() => {
        'number': number,
        'date': date.toIso8601String(),
        'customer': customer,
        'phone': phone,
        'method': method,
        'lines': lines.map((l) => l.toJson()).toList(),
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        number: j['number'],
        date: DateTime.parse(j['date']),
        customer: j['customer'],
        phone: j['phone'] ?? '',
        method: j['method'] ?? 'Cash',
        lines: [for (final l in j['lines']) SaleLine.fromJson(l)],
        payments: [for (final p in j['payments']) Payment.fromJson(p)],
      );
}

class Expense {
  Expense(this.description, this.amount, this.date,
      {this.category = 'Other'});
  final String description;
  final int amount;
  final DateTime date;
  final String category;

  Map<String, dynamic> toJson() => {
        'description': description,
        'amount': amount,
        'date': date.toIso8601String(),
        'category': category,
      };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        j['description'],
        j['amount'],
        DateTime.parse(j['date']),
        category: j['category'] ?? 'Other',
      );
}

/// One entry in the repair price list, e.g. "Screen replacement".
class PriceItem {
  PriceItem(this.name, this.price);
  final String name;
  final int price;

  Map<String, dynamic> toJson() => {'name': name, 'price': price};

  factory PriceItem.fromJson(Map<String, dynamic> j) =>
      PriceItem(j['name'], j['price']);
}

class LogEntry {
  LogEntry(this.text, this.date);
  final String text;
  final DateTime date;

  Map<String, dynamic> toJson() =>
      {'text': text, 'date': date.toIso8601String()};

  factory LogEntry.fromJson(Map<String, dynamic> j) =>
      LogEntry(j['text'], DateTime.parse(j['date']));
}

const repairStatuses = ['Received', 'Repairing', 'Ready', 'Collected'];

class Repair {
  Repair({required this.number, required this.date});

  final int number;
  final DateTime date;
  String customer = '';
  String phone = '';
  String device = '';
  String imei = '';
  String fault = '';
  String condition = '';
  int warrantyDays = 30;
  int partsCost = 0;
  String status = repairStatuses.first;
  DateTime? readyAt;
  DateTime? collectedAt;

  /// Charges copied from the price list; each price can be changed per job.
  final List<PriceItem> items = [];
  final List<Payment> payments = [];

  int get total => items.fold<int>(0, (sum, i) => sum + i.price);
  int get paid => payments.fold<int>(0, (sum, p) => sum + p.amount);
  int get balance => total - paid;

  /// Ready for 7 or more days and still not collected.
  bool get waitingTooLong =>
      status == 'Ready' &&
      readyAt != null &&
      DateTime.now().difference(readyAt!).inDays >= 7;

  Map<String, dynamic> toJson() => {
        'number': number,
        'date': date.toIso8601String(),
        'customer': customer,
        'phone': phone,
        'device': device,
        'imei': imei,
        'fault': fault,
        'condition': condition,
        'warrantyDays': warrantyDays,
        'partsCost': partsCost,
        'status': status,
        'readyAt': readyAt?.toIso8601String(),
        'collectedAt': collectedAt?.toIso8601String(),
        'items': items.map((i) => i.toJson()).toList(),
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  factory Repair.fromJson(Map<String, dynamic> j) {
    final r = Repair(number: j['number'], date: DateTime.parse(j['date']))
      ..customer = j['customer']
      ..phone = j['phone']
      ..device = j['device']
      ..imei = j['imei']
      ..fault = j['fault']
      ..condition = j['condition']
      ..warrantyDays = j['warrantyDays']
      ..partsCost = j['partsCost']
      ..status = j['status'];
    if (j['readyAt'] != null) r.readyAt = DateTime.parse(j['readyAt']);
    if (j['collectedAt'] != null) {
      r.collectedAt = DateTime.parse(j['collectedAt']);
    }
    r.items.addAll([for (final i in j['items']) PriceItem.fromJson(i)]);
    r.payments.addAll([for (final p in j['payments']) Payment.fromJson(p)]);
    return r;
  }
}
