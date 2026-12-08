import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../dashboard/dashboard_repository.dart' show DemoScenario;
import 'demo_transactions.dart';
import 'transaction_json.dart';
import 'transaction_writes.dart' show DemoMonthSource;
import 'transaction_models.dart';
import '../wallets/payment_instruments.dart' show PaymentInstrument;

/// Where «العمليات» gets its data. The real implementation calls the API
/// endpoints named on each method and maps the JSON into the models; the
/// screen never knows which one it has.
abstract interface class TransactionsRepository {
  /// Demo data: the screen says so on the figures.
  bool get isDemo;

  /// `GET /api/income` or `GET /api/expenses` with [TxQuery.toParameters] — searched, filtered and paged by the server.
  Future<TxPage> fetchPage(TxQuery query);

  /// `GET /api/income/:id` or `GET /api/expenses/:id`.
  Future<TxRecord> fetchRecord(TxKind kind, int id);

  /// `GET /api/ledger?year&month` — every wallet movement of the month, newest first, at most [ledgerLimit].
  Future<List<LedgerMovement>> fetchLedger({required int year, required int month});

  /// `GET /api/reports/monthly?year&month` → `summary`.
  Future<MonthTotals> fetchMonthTotals({required int year, required int month});

  /// `GET /api/wallets`, `/api/categories`, `/api/income-sources`, `/api/transaction-tags`.
  Future<FilterOptions> fetchFilterOptions();
}

/// The API's limit on `GET /api/ledger` (the newest movements of the month).
const ledgerLimit = 500;

class TransactionsLoadFailure implements Exception {
  const TransactionsLoadFailure(this.message);

  /// Arabic key for `context.t`.
  final String message;
}

/// DEMO: an invented account (see demo_transactions.dart), answered the way
/// the server answers — same filters, search columns, sort, paging and
/// totals — after a short, network-like delay. Never contacts the API.
class DemoTransactionsRepository implements TransactionsRepository, DemoMonthSource {
  DemoTransactionsRepository({this.scenario = DemoScenario.data, this.latency = const Duration(milliseconds: 450), DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DemoScenario scenario;
  final Duration latency;
  final DateTime Function() _clock;
  final _months = <int, DemoMonth>{};

  /// The demo instruments (set by the demo repositories): offered as a filter.
  Future<List<PaymentInstrument>> Function()? instruments;

  @override
  bool get isDemo => true;

  /// The demo month (the writes add to it, so the lists show what was saved).
  @override
  DemoMonth month(int year, int month) => _month(year, month);

  @override
  Iterable<DemoMonth> get months => _months.values;

  DemoMonth _month(int year, int month) => _months.putIfAbsent(year * 100 + month, () => scenario == DemoScenario.empty ? DemoMonth.empty() : demoMonth(year, month, _clock()));

  Future<void> _wait() async {
    await Future<void>.delayed(latency);
    if (scenario == DemoScenario.error) throw const TransactionsLoadFailure('تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.');
  }

  @override
  Future<TxPage> fetchPage(TxQuery q) async {
    await _wait();
    final needle = q.search?.trim().toLowerCase();
    // As the server: wallet, currency, source/category, any of the tags, and the
    // search text in notes, description, wallet, source/category and amount (ILIKE).
    final matching = _month(q.year, q.month).records.where((r) {
      if (r.kind != q.kind) return false;
      if (q.walletId != null && r.walletId != q.walletId) return false;
      if (q.currency != null && r.currency != q.currency) return false;
      if (q.refId != null && r.refId != q.refId) return false;
      if (q.instrumentId != null && r.instrumentId != q.instrumentId) return false;
      if (q.tagIds.isNotEmpty && !r.tags.any((t) => q.tagIds.contains(t.id))) return false;
      if (needle != null && needle.isNotEmpty) {
        final haystack = [r.notes, r.description, r.walletName, r.refName, r.instrumentName, r.amount.formatAbs().replaceAll(',', '')];
        if (!haystack.any((h) => h != null && h.toLowerCase().contains(needle))) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
    final sums = <String, (Money, int)>{};
    for (final r in matching) {
      final (sum, count) = sums[r.currency] ?? (Money.zero, 0);
      sums[r.currency] = (sum + r.amount, count + 1);
    }
    final start = (q.page - 1) * q.pageSize;
    return TxPage(
      items: matching.skip(start).take(q.pageSize).toList(),
      total: matching.length,
      totals: [for (final e in sums.entries) CurrencyAmount(currency: e.key, amount: e.value.$1, count: e.value.$2)],
      page: q.page,
      pageSize: q.pageSize,
    );
  }

  @override
  Future<TxRecord> fetchRecord(TxKind kind, int id) async {
    await _wait();
    for (final m in _months.values) {
      for (final r in m.records) {
        if (r.kind == kind && r.id == id) return r;
      }
    }
    throw const TransactionsLoadFailure('السجل غير موجود — ربما حُذف');
  }

  @override
  Future<List<LedgerMovement>> fetchLedger({required int year, required int month}) async {
    await _wait();
    return _month(year, month).ledger.take(ledgerLimit).toList();
  }

  @override
  Future<MonthTotals> fetchMonthTotals({required int year, required int month}) async {
    await _wait();
    var income = Money.zero;
    var expenses = Money.zero;
    for (final r in _month(year, month).records) {
      if (r.kind == TxKind.income) {
        income = income + r.amount;
      } else {
        expenses = expenses + r.amount;
      }
    }
    return MonthTotals(totalIncome: income, totalExpenses: expenses, net: income - expenses);
  }

  @override
  Future<FilterOptions> fetchFilterOptions() async {
    await _wait();
    if (scenario == DemoScenario.empty) return const FilterOptions(wallets: [], categories: [], incomeSources: [], tags: []);
    final list = await instruments?.call() ?? const <PaymentInstrument>[];
    return FilterOptions(wallets: demoFilterOptions.wallets, categories: demoFilterOptions.categories, incomeSources: demoFilterOptions.incomeSources, tags: demoFilterOptions.tags, instruments: [for (final i in list) i.option]);
  }
}


/// The server: every figure, filter, search and total comes from the API.
class ApiTransactionsRepository implements TransactionsRepository {
  ApiTransactionsRepository(this._api);

  final ApiClient _api;

  @override
  bool get isDemo => false;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      throw TransactionsLoadFailure(e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  @override
  Future<TxPage> fetchPage(TxQuery query) => _guard(() async => txPageFromJson(query.kind, await _api.get('/${query.kind.path}', query: query.toParameters()) as Json));

  @override
  Future<TxRecord> fetchRecord(TxKind kind, int id) => _guard(() async => txRecordFromJson(kind, await _api.get('/${kind.path}/$id') as Json));

  @override
  Future<List<LedgerMovement>> fetchLedger({required int year, required int month}) => _guard(() async {
        final rows = await _api.get('/ledger', query: {'year': year, 'month': month}) as List;
        return [for (final r in rows) ledgerMovementFromJson(r as Json)];
      });

  @override
  Future<MonthTotals> fetchMonthTotals({required int year, required int month}) => _guard(() async {
        final summary = (await _api.get('/reports/monthly', query: {'year': year, 'month': month}) as Json).obj('summary');
        return MonthTotals(totalIncome: summary.money('totalIncome'), totalExpenses: summary.money('totalExpenses'), net: summary.money('net'));
      });

  /// Every instrument, archived too. A server without them (or a failure) offers none: the rest still loads.
  Future<List<Object?>> _instruments() async {
    try {
      return await _api.get('/instruments', query: {'status': 'all'}) as List;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<FilterOptions> fetchFilterOptions() => _guard(() async {
        final results = await Future.wait([_api.get('/wallets'), _api.get('/categories'), _api.get('/income-sources'), _api.get('/transaction-tags'), _instruments()]);
        bool active(Json j) => j['status'] == null || j['status'] == 'active';
        return FilterOptions(
          wallets: [for (final w in (results[0] as List).cast<Json>()) if (active(w)) walletOptionFromJson(w)],
          categories: [for (final c in (results[1] as List).cast<Json>()) if (active(c)) refOptionFromJson(c)],
          incomeSources: [for (final c in (results[2] as List).cast<Json>()) if (active(c)) refOptionFromJson(c)],
          tags: [for (final t in (results[3] as List).cast<Json>()) tagFromJson(t)],
          instruments: [for (final i in (results[4] as List).cast<Json>()) PaymentInstrument.fromJson(i).option],
        );
      });
}
