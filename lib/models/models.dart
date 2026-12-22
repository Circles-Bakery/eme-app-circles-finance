/// Plain-Dart models for the cb* tables. Field ids match the mediadb
/// field definitions exactly (plugins/catalog/html/data/fields/cb*.xml).

DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString();
  final d = DateTime.tryParse(s);
  if (d == null) return null;
  // The server stores full instants and echoes them back as UTC (e.g.
  // 2026-12-22T22:45:30.000Z). Keep the time of day: display in the
  // device's local timezone. Legacy date-only rows were stored as
  // midnight in the server's timezone (EST), so they normalize to
  // midnight local on UTC-6 devices; other timezones may shift by a
  // day, which is acceptable for historical data.
  return d.toLocal();
}

/// Formats [d] for the server: UTC ISO-8601 with exactly three
/// fractional-second digits and a trailing Z (e.g.
/// 2026-12-22T22:45:30.123Z). The server's date parser silently drops
/// values that carry fractional seconds without a zone designator, and
/// it stores the instant exactly, so the time of day survives the round
/// trip.
String serverDate(DateTime d) {
  final u = d.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
      'T${two(u.hour)}:${two(u.minute)}:${two(u.second)}'
      '.${u.millisecond.toString().padLeft(3, '0')}Z';
}

double _dbl(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);

bool _bool(dynamic v) => v == true || v == 'true';

String _str(dynamic v) => v?.toString() ?? '';

/// List-type fields come back from the server as `{'id': ..., 'name': ...}`
/// (or a list containing that map), not as plain strings. Extract the id.
String _listId(dynamic v) {
  if (v is Map) return _str(v['id']);
  if (v is List && v.isNotEmpty) return _listId(v.first);
  return _str(v);
}

class Expense {
  String id;
  DateTime date;
  String location; // cblocation id: main | panna | tzununa | kiosk
  double amount;
  String currency;
  String category; // cbcategory id
  String vendor; // free text or vendor name
  String paymentMethod; // cbpaymentmethod id
  String paidBy; // user id
  String receipt; // asset id
  bool hasInvoice;
  String notes;
  double quantity;
  String unit;
  bool needsReview;
  String approvedBy;
  DateTime? approvedDate;
  String expensesource; // cbsources id: manual | csvimport

  Expense({
    required this.id,
    DateTime? date,
    this.location = 'main',
    this.amount = 0,
    this.currency = 'GTQ',
    this.category = 'other',
    this.vendor = '',
    this.paymentMethod = 'cash',
    this.paidBy = '',
    this.receipt = '',
    this.hasInvoice = false,
    this.notes = '',
    this.quantity = 0,
    this.unit = '',
    this.needsReview = false,
    this.approvedBy = '',
    this.approvedDate,
    this.expensesource = 'manual',
  }) : date = date ?? DateTime.now();

  factory Expense.fromMap(String id, Map<String, dynamic> m) => Expense(
        id: id,
        date: _date(m['date']),
        location: _listId(m['location']).isEmpty ? 'main' : _listId(m['location']),
        amount: _dbl(m['amount']),
        currency: _str(m['currency']).isEmpty ? 'GTQ' : _str(m['currency']),
        category: _listId(m['category']),
        vendor: _str(m['vendor']),
        paymentMethod: _listId(m['paymentmethod']),
        paidBy: _str(m['paidby']),
        receipt: _str(m['receipt']),
        hasInvoice: _bool(m['hasinvoice']),
        notes: _str(m['notes']),
        quantity: _dbl(m['quantity']),
        unit: _str(m['unit']),
        needsReview: _bool(m['needsreview']),
        approvedBy: _str(m['expenseapprovedby']),
        approvedDate: _date(m['approveddate']),
        expensesource: _listId(m['expensesource']).isEmpty ? 'manual' : _listId(m['expensesource']),
      );

  Map<String, dynamic> toMap() => {
        'date': serverDate(date),
        'location': location,
        'amount': amount,
        'currency': currency,
        'category': category,
        'vendor': vendor,
        'paymentmethod': paymentMethod,
        'paidby': paidBy,
        'receipt': receipt,
        'hasinvoice': hasInvoice,
        'notes': notes,
        'quantity': quantity,
        'unit': unit,
        'needsreview': needsReview,
        'expenseapprovedby': approvedBy,
        if (approvedDate != null)
          'approveddate': serverDate(approvedDate!),
        'expensesource': expensesource,
      };

  bool get isPettyCash => paymentMethod == 'pettycash';
}

class Loss {
  String id;
  DateTime date;
  String location;
  String product;
  double quantity;
  String unit;
  String reason; // cblossreason id
  double estimatedValue;
  String photo; // asset id
  String notes;

  Loss({
    required this.id,
    DateTime? date,
    this.location = 'main',
    this.product = '',
    this.quantity = 1,
    this.unit = '',
    this.reason = 'unsold',
    this.estimatedValue = 0,
    this.photo = '',
    this.notes = '',
  }) : date = date ?? DateTime.now();

  factory Loss.fromMap(String id, Map<String, dynamic> m) => Loss(
        id: id,
        date: _date(m['date']),
        location: _listId(m['location']).isEmpty ? 'main' : _listId(m['location']),
        product: _str(m['product']),
        quantity: _dbl(m['quantity']),
        unit: _str(m['unit']),
        reason: _listId(m['reason']),
        estimatedValue: _dbl(m['estimatedvalue']),
        photo: _str(m['photo']),
        notes: _str(m['notes']),
      );

  Map<String, dynamic> toMap() => {
        'date': serverDate(date),
        'location': location,
        'product': product,
        'quantity': quantity,
        'unit': unit,
        'reason': reason,
        'estimatedvalue': estimatedValue,
        'photo': photo,
        'notes': notes,
      };
}

class Vendor {
  final String id;
  final String name;
  final String notes;
  final DateTime? lastUsed;

  const Vendor({required this.id, required this.name, this.notes = '', this.lastUsed});

  factory Vendor.fromMap(String id, Map<String, dynamic> m) => Vendor(
        id: id,
        name: _str(m['name']),
        notes: _str(m['notes']),
        lastUsed: _date(m['lastused']),
      );
}

class Sale {
  String id;
  DateTime date;
  String location;
  String register;
  double netAmount;
  double grossAmount;
  double taxAmount;
  int orders;
  bool imported;

  Sale({
    required this.id,
    DateTime? date,
    this.location = 'main',
    this.register = '',
    this.netAmount = 0,
    this.grossAmount = 0,
    this.taxAmount = 0,
    this.orders = 0,
    this.imported = false,
  }) : date = date ?? DateTime.now();

  factory Sale.fromMap(String id, Map<String, dynamic> m) => Sale(
        id: id,
        date: _date(m['date']),
        location: _listId(m['location']).isEmpty ? 'main' : _listId(m['location']),
        register: _str(m['register']),
        netAmount: _dbl(m['netamount']),
        grossAmount: _dbl(m['grossamount']),
        taxAmount: _dbl(m['taxamount']),
        orders: _dbl(m['orders']).toInt(),
        imported: _bool(m['imported']),
      );

  Map<String, dynamic> toMap() => {
        'date': serverDate(date),
        'location': location,
        'register': register,
        'netamount': netAmount,
        'grossamount': grossAmount,
        'taxamount': taxAmount,
        'orders': orders,
        'imported': imported,
      };
}

class InventoryItem {
  final String id;
  final String name;
  final String unit;
  final double currentStock;
  final double lowStockThreshold;
  final double cost;
  final String location;

  const InventoryItem({
    required this.id,
    required this.name,
    this.unit = 'pza',
    this.currentStock = 0,
    this.lowStockThreshold = 0,
    this.cost = 0,
    this.location = 'main',
  });

  factory InventoryItem.fromMap(String id, Map<String, dynamic> m) => InventoryItem(
        id: id,
        name: _str(m['name']),
        unit: _str(m['unit']).isEmpty ? 'pza' : _str(m['unit']),
        currentStock: _dbl(m['currentstock']),
        lowStockThreshold: _dbl(m['lowstockthreshold']),
        cost: _dbl(m['cost']),
        location: _listId(m['location']).isEmpty ? 'main' : _listId(m['location']),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'unit': unit,
        'currentstock': currentStock,
        'lowstockthreshold': lowStockThreshold,
        'cost': cost,
        'location': location,
      };

  bool get isLow => currentStock <= lowStockThreshold;
}

class InventoryMove {
  final String id;
  final String item; // cbinventoryitem id
  final DateTime date;
  final String location;
  final double quantityChange;
  final String moveType; // cbmovementtype id
  final String notes;

  InventoryMove({
    required this.id,
    required this.item,
    DateTime? date,
    this.location = 'main',
    this.quantityChange = 0,
    this.moveType = 'adjustment',
    this.notes = '',
  }) : date = date ?? DateTime.now();

  factory InventoryMove.fromMap(String id, Map<String, dynamic> m) => InventoryMove(
        id: id,
        item: _str(m['item']),
        date: _date(m['date']) ?? DateTime.now(),
        location: _listId(m['location']).isEmpty ? 'main' : _listId(m['location']),
        quantityChange: _dbl(m['quantitychange']),
        moveType: _listId(m['movetype']).isEmpty ? 'adjustment' : _listId(m['movetype']),
        notes: _str(m['notes']),
      );

  Map<String, dynamic> toMap() => {
        'item': item,
        'date': serverDate(date),
        'location': location,
        'quantitychange': quantityChange,
        'movetype': moveType,
        'notes': notes,
      };
}

class StaffRole {
  final String id; // usually the username
  final String username;
  final String role; // cbrolelevel id: owner | manager | staff
  final String fullname;

  const StaffRole({required this.id, required this.username, this.role = 'staff', this.fullname = ''});

  factory StaffRole.fromMap(String id, Map<String, dynamic> m) => StaffRole(
        id: id,
        username: _str(m['username']).isEmpty ? id : _str(m['username']),
        role: _listId(m['role']).isEmpty ? 'staff' : _listId(m['role']),
        fullname: _str(m['fullname']),
      );

  Map<String, dynamic> toMap() => {
        'username': username,
        'role': role,
        'fullname': fullname,
      };
}

/// A SAT tax obligation recorded for a fiscal period (cbtax table). The
/// dashboard estimates upcoming obligations per registration regime; a row
/// here is the recorded/filed side of that picture.
class Tax {
  String id;
  DateTime date; // date the obligation was recorded
  String taxType; // cbtaxtype id: iva | isr | iso
  String period; // fiscal period, e.g. "2026-11"
  String form; // SAT form, e.g. "SAT-2237"
  double amount;
  String currency;
  bool paid;
  DateTime? paidDate;
  String notes;

  Tax({
    required this.id,
    DateTime? date,
    this.taxType = 'iva',
    this.period = '',
    this.form = '',
    this.amount = 0,
    this.currency = 'GTQ',
    this.paid = false,
    this.paidDate,
    this.notes = '',
  }) : date = date ?? DateTime.now();

  factory Tax.fromMap(String id, Map<String, dynamic> m) => Tax(
        id: id,
        date: _date(m['date']),
        taxType: _listId(m['taxtype']).isEmpty ? 'iva' : _listId(m['taxtype']),
        period: _str(m['period']),
        form: _str(m['form']),
        amount: _dbl(m['amount']),
        currency: _str(m['currency']).isEmpty ? 'GTQ' : _str(m['currency']),
        paid: _bool(m['paid']),
        paidDate: _date(m['paiddate']),
        notes: _str(m['notes']),
      );

  Map<String, dynamic> toMap() => {
        'date': serverDate(date),
        'taxtype': taxType,
        'period': period,
        'form': form,
        'amount': amount,
        'currency': currency,
        'paid': paid,
        if (paidDate != null)
          'paiddate': serverDate(paidDate!),
        'notes': notes,
      };
}
