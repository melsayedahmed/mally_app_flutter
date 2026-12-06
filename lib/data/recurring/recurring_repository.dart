import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// One occurrence of a schedule: recorded, waiting to be confirmed, skipped, or failed (with why).
class Occurrence {
  const Occurrence({required this.id, required this.date, required this.status, required this.error});

  factory Occurrence.fromJson(Json j) => Occurrence(id: j['id'] as int, date: j.day('date'), status: j.str('status') ?? 'created', error: j.str('error'));

  final int id;
  final DateTime date;

  /// created · pending · skipped · failed
  final String status;
  final String? error;
}

/// A recurring income, expense or transfer (RecurringItem / RecurringDetail).
class Recurring {
  const Recurring({
    required this.id,
    required this.kind,
    required this.name,
    required this.amount,
    required this.currency,
    required this.notes,
    required this.walletId,
    required this.walletName,
    required this.toWalletId,
    required this.toWalletName,
    required this.categoryId,
    required this.categoryName,
    required this.incomeSourceId,
    required this.incomeSourceName,
    required this.frequency,
    required this.interval,
    required this.startDate,
    required this.endDate,
    required this.maxOccurrences,
    required this.autoCreate,
    required this.status,
    required this.nextDate,
    required this.occurrencesDone,
    required this.pendingCount,
    required this.lastError,
    this.upcoming = const [],
    this.occurrences = const [],
  });

  factory Recurring.fromJson(Json j) => Recurring(
        id: j['id'] as int,
        kind: j['kind'] as String,
        name: j['name'] as String,
        amount: j.money('amount'),
        currency: j.str('currency') ?? 'EGP',
        notes: j.str('notes'),
        walletId: j['walletId'] as int,
        walletName: j.str('walletName') ?? '',
        toWalletId: j['toWalletId'] as int?,
        toWalletName: j.str('toWalletName'),
        categoryId: j['categoryId'] as int?,
        categoryName: j.str('categoryName'),
        incomeSourceId: j['incomeSourceId'] as int?,
        incomeSourceName: j.str('incomeSourceName'),
        frequency: j.str('frequency') ?? 'monthly',
        interval: j['interval'] as int? ?? 1,
        startDate: j.day('startDate'),
        endDate: j.dayOrNull('endDate'),
        maxOccurrences: j['maxOccurrences'] as int?,
        autoCreate: j['autoCreate'] as bool? ?? true,
        status: j.str('status') ?? 'active',
        nextDate: j.dayOrNull('nextDate'),
        occurrencesDone: j['occurrencesDone'] as int? ?? 0,
        pendingCount: j['pendingCount'] as int? ?? 0,
        lastError: j.str('lastError'),
        upcoming: [for (final d in (j['upcoming'] as List? ?? const [])) parseDay(d as String)],
        occurrences: [for (final o in j.list('occurrences')) Occurrence.fromJson(o)],
      );

  final int id;

  /// income · expense · transfer
  final String kind;
  final String name;
  final Money amount;
  final String currency;
  final String? notes;
  final int walletId;
  final String walletName;
  final int? toWalletId;
  final String? toWalletName;
  final int? categoryId;
  final String? categoryName;
  final int? incomeSourceId;
  final String? incomeSourceName;

  /// daily · weekly · monthly · quarterly · yearly
  final String frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;
  final int? maxOccurrences;

  /// Recorded on its date (true), or waits to be confirmed (false).
  final bool autoCreate;

  /// active · paused · ended
  final String status;
  final DateTime? nextDate;
  final int occurrencesDone;
  final int pendingCount;
  final String? lastError;
  final List<DateTime> upcoming;
  final List<Occurrence> occurrences;
}

/// What the schedule form sends (recurringCreateSchema / recurringUpdateSchema).
class RecurringDraft {
  const RecurringDraft({required this.kind, required this.name, required this.amount, required this.walletId, required this.frequency, required this.startDate, this.interval = 1, this.toWalletId, this.refId, this.endDate, this.maxOccurrences, this.autoCreate = true, this.notes = ''});

  final String kind;
  final String name;
  final String amount;
  final int walletId;
  final int? toWalletId;

  /// Category (expense) or income source (income).
  final int? refId;
  final String frequency;
  final int interval;
  final DateTime startDate;
  final DateTime? endDate;
  final int? maxOccurrences;
  final bool autoCreate;
  final String notes;

  Json toJson({bool update = false}) => {
        if (!update) 'kind': kind,
        'name': name.trim(),
        'amount': amount,
        'walletId': walletId,
        if (kind == 'transfer') 'toWalletId': toWalletId,
        if (kind == 'expense') 'categoryId': refId,
        if (kind == 'income') 'incomeSourceId': refId,
        'frequency': frequency,
        'interval': interval,
        'startDate': isoDay(startDate),
        'endDate': endDate == null ? null : isoDay(endDate!),
        'maxOccurrences': maxOccurrences,
        'autoCreate': autoCreate,
        'notes': notes.trim(),
      };
}

abstract interface class RecurringRepository {
  Future<List<Recurring>> list();

  Future<Recurring> get(int id);

  Future<Recurring> create(RecurringDraft draft);

  Future<Recurring> update(int id, RecurringDraft draft);

  /// pause · resume · end
  Future<void> setStatus(int id, String action);

  Future<void> skipNext(int id);

  Future<void> delete(int id);

  /// A waiting (or failed) occurrence: record it now…
  Future<void> confirm(int occurrenceId);

  /// …or skip it.
  Future<void> skip(int occurrenceId);
}

class ApiRecurringRepository implements RecurringRepository {
  ApiRecurringRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Recurring>> list() => guardWrite(() async => [for (final r in (await _api.get('/recurring-transactions') as List).cast<Json>()) Recurring.fromJson(r)]);

  @override
  Future<Recurring> get(int id) => guardWrite(() async => Recurring.fromJson(await _api.get('/recurring-transactions/$id') as Json));

  @override
  Future<Recurring> create(RecurringDraft draft) => guardWrite(() async => Recurring.fromJson(await _api.post('/recurring-transactions', draft.toJson()) as Json));

  @override
  Future<Recurring> update(int id, RecurringDraft draft) => guardWrite(() async => Recurring.fromJson(await _api.patch('/recurring-transactions/$id', draft.toJson(update: true)) as Json));

  @override
  Future<void> setStatus(int id, String action) => guardWrite(() => _api.post('/recurring-transactions/$id/$action'));

  @override
  Future<void> skipNext(int id) => guardWrite(() => _api.post('/recurring-transactions/$id/skip-next'));

  @override
  Future<void> delete(int id) => guardWrite(() => _api.delete('/recurring-transactions/$id'));

  @override
  Future<void> confirm(int occurrenceId) => guardWrite(() => _api.post('/recurring-transactions/occurrences/$occurrenceId/confirm'));

  @override
  Future<void> skip(int occurrenceId) => guardWrite(() => _api.post('/recurring-transactions/occurrences/$occurrenceId/skip'));
}

/// DEMO: two invented schedules, read-only (writes need the server's scheduling).
class DemoRecurringRepository implements RecurringRepository {
  static const _refused = WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');

  List<Recurring> _demo() {
    final now = DateTime.now();
    Json item(int id, String kind, String name, String amount, String freq, DateTime start, {bool auto = true, String? category, String? toWallet}) => {
          'id': id,
          'kind': kind,
          'name': name,
          'amount': amount,
          'walletId': 1,
          'walletName': 'كاش',
          'toWalletId': toWallet == null ? null : 2,
          'toWalletName': toWallet,
          'categoryName': category,
          'frequency': freq,
          'interval': 1,
          'startDate': isoDay(start),
          'autoCreate': auto,
          'status': 'active',
          'nextDate': isoDay(DateTime(now.year, now.month + 1, start.day)),
          'occurrencesDone': 3,
          'pendingCount': auto ? 0 : 1,
          'upcoming': [for (var i = 1; i <= 4; i++) isoDay(DateTime(now.year, now.month + i, start.day))],
          'occurrences': [
            {'id': id * 10 + 1, 'date': isoDay(DateTime(now.year, now.month, start.day)), 'status': auto ? 'created' : 'pending'},
            {'id': id * 10 + 2, 'date': isoDay(DateTime(now.year, now.month - 1, start.day)), 'status': 'created'},
          ],
        };
    return [
      Recurring.fromJson(item(1, 'expense', 'إنترنت البيت', '450.00', 'monthly', DateTime(now.year, now.month - 3, 5), category: 'فواتير')),
      Recurring.fromJson(item(2, 'transfer', 'تحويل للادخار', '2000.00', 'monthly', DateTime(now.year, now.month - 3, 1), auto: false, toWallet: 'البنك')),
    ];
  }

  @override
  Future<List<Recurring>> list() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return _demo();
  }

  @override
  Future<Recurring> get(int id) async => _demo().firstWhere((r) => r.id == id);

  @override
  Future<Recurring> create(RecurringDraft draft) async => throw _refused;

  @override
  Future<Recurring> update(int id, RecurringDraft draft) async => throw _refused;

  @override
  Future<void> setStatus(int id, String action) async => throw _refused;

  @override
  Future<void> skipNext(int id) async => throw _refused;

  @override
  Future<void> delete(int id) async => throw _refused;

  @override
  Future<void> confirm(int occurrenceId) async => throw _refused;

  @override
  Future<void> skip(int occurrenceId) async => throw _refused;
}
