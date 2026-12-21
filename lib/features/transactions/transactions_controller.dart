import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/money/money.dart';
import '../../core/period/period.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/transactions/transactions_repository.dart';

/// The type chips of the web's phone page.
enum TypeChip {
  all('كل الحركات'),
  expense('مصروفات'),
  income('دخل'),
  transfer('تحويلات'),
  settle('سلف وديون');

  const TypeChip(this.label);

  /// Arabic key for `context.t`.
  final String label;

  /// Income and expenses come from their own server lists (searched, filtered and paged there).
  TxKind? get txKind => switch (this) {
        TypeChip.income => TxKind.income,
        TypeChip.expense => TxKind.expense,
        _ => null,
      };

  /// The ledger kinds a chip keeps (null: every movement).
  Set<MovementKind>? get ledgerKinds => switch (this) {
        TypeChip.transfer => const {MovementKind.transferIn, MovementKind.transferOut},
        TypeChip.settle => const {MovementKind.loanGiven, MovementKind.loanRepaymentReceived, MovementKind.debtReceived, MovementKind.debtRepayment},
        _ => null,
      };
}

/// What the list is filtered by. The search text is what is typed; the list follows it after a short pause.
@immutable
class TxFilters {
  const TxFilters({this.chip = TypeChip.all, this.search = '', this.walletId, this.currency, this.refId, this.subcategoryId, this.instrumentId, this.tagIds = const []});

  final TypeChip chip;
  final String search;
  final int? walletId;
  final String? currency;

  /// Income source (income chip) or category (expenses chip).
  final int? refId;

  /// Expenses: a subcategory of [refId].
  final int? subcategoryId;

  /// Records made with this payment instrument (income and expenses).
  final int? instrumentId;
  final List<int> tagIds;

  /// Filters of the sheet in use (the filter button's badge).
  int get count => (walletId != null ? 1 : 0) + (currency != null ? 1 : 0) + (refId != null ? 1 : 0) + (instrumentId != null ? 1 : 0) + (tagIds.isNotEmpty ? 1 : 0);

  bool get any => count > 0 || search.isNotEmpty;

  TxFilters copyWith({TypeChip? chip, String? search, int? Function()? walletId, String? Function()? currency, int? Function()? refId, int? Function()? subcategoryId, int? Function()? instrumentId, List<int>? tagIds}) => TxFilters(
        chip: chip ?? this.chip,
        search: search ?? this.search,
        walletId: walletId == null ? this.walletId : walletId(),
        currency: currency == null ? this.currency : currency(),
        refId: refId == null ? this.refId : refId(),
        // Another category lets its subcategory go.
        subcategoryId: subcategoryId != null ? subcategoryId() : (refId != null ? null : this.subcategoryId),
        instrumentId: instrumentId == null ? this.instrumentId : instrumentId(),
        tagIds: tagIds ?? this.tagIds,
      );
}

/// One line of the list, whatever it came from.
sealed class TxListItem {
  const TxListItem();

  DateTime get date;
  MovementKind get kind;
  String get currency;

  /// What it did to its wallet: + in, − out.
  Money get signedAmount;
  bool get inflow => kind.isInflow;
}

/// An income or expense record (from its server list).
class RecordItem extends TxListItem {
  const RecordItem(this.record);

  final TxRecord record;

  @override
  DateTime get date => record.date;
  @override
  MovementKind get kind => record.kind == TxKind.income ? MovementKind.income : MovementKind.expense;
  @override
  String get currency => record.currency;

  /// A transfer fee shows what left the wallet (transfer + fee); the fee alone is the expense.
  @override
  Money get signedAmount {
    final shown = record.outgoingTotal ?? record.amount;
    return inflow ? shown : -shown;
  }
}

/// Any wallet movement of the month (the ledger).
class MovementItem extends TxListItem {
  const MovementItem(this.movement);

  final LedgerMovement movement;

  @override
  DateTime get date => movement.date;
  @override
  MovementKind get kind => movement.kind;
  @override
  String get currency => movement.currency;
  @override
  Money get signedAmount => kind == MovementKind.unknown ? movement.amount : (inflow ? movement.amount : -movement.amount);
}

/// A day of the list, newest day first; each day keeps the order its items came in.
class DayGroup {
  const DayGroup(this.date, this.items);

  final DateTime date;
  final List<TxListItem> items;
}

sealed class ResultsState {
  const ResultsState();
}

class ResultsLoading extends ResultsState {
  const ResultsLoading();
}

class ResultsFailed extends ResultsState {
  const ResultsFailed(this.message);

  /// Arabic key for `context.t`.
  final String message;
}

class ResultsReady extends ResultsState {
  const ResultsReady({
    required this.groups,
    required this.total,
    required this.totals,
    required this.fromLedger,
    required this.capped,
    required this.hasMore,
    required this.generation,
    this.stale = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<DayGroup> groups;

  /// Matching rows over every page.
  final int total;

  /// Income / expenses: the matching rows' sum per currency (from the server). Null for ledger chips.
  final List<CurrencyAmount>? totals;

  /// The list is the month's movements (all / transfers / loans & debts), filtered on the phone.
  final bool fromLedger;

  /// The ledger reached its limit: older movements of the month don't show.
  final bool capped;
  final bool hasMore;

  /// Changes with every new result set (not with a page appended): the list fades in again.
  final int generation;

  /// A new query is loading; these are the previous results.
  final bool stale;
  final bool loadingMore;
  final bool loadMoreFailed;

  bool get isEmpty => groups.isEmpty;

  ResultsReady copyWith({bool? stale, bool? loadingMore, bool? loadMoreFailed}) => ResultsReady(
        groups: groups,
        total: total,
        totals: totals,
        fromLedger: fromLedger,
        capped: capped,
        hasMore: hasMore,
        generation: generation,
        stale: stale ?? this.stale,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
      );
}

sealed class SummaryState {
  const SummaryState();
}

class SummaryLoading extends SummaryState {
  const SummaryLoading();
}

class SummaryReady extends SummaryState {
  const SummaryReady(this.totals, this.period, {this.stale = false});

  final MonthTotals totals;
  final MonthPeriod period;
  final bool stale;
}

class SummaryFailed extends SummaryState {
  const SummaryFailed();
}

/// «العمليات», as the web's phone page: income and expenses come from their
/// server lists (search, filters and totals done by the server, page after
/// page); «الكل», «تحويلات» and «سلف وديون» come from the month's movements,
/// filtered here by type, wallet, currency and the search text. Each piece of
/// state is its own notifier, so a change rebuilds only what shows it.
/// Answers that arrive after a newer request are dropped.
class TransactionsController {
  TransactionsController(this._repository, this._period) {
    _period.addListener(_onPeriod);
  }

  final TransactionsRepository _repository;
  final SelectedPeriod _period;

  final filters = ValueNotifier<TxFilters>(const TxFilters());
  final results = ValueNotifier<ResultsState>(const ResultsLoading());
  final summary = ValueNotifier<SummaryState>(const SummaryLoading());
  final options = ValueNotifier<FilterOptions?>(null);

  /// Translates a movement label for the search (the labels are searched in the language shown).
  String Function(String arabic) translate = _identity;
  static String _identity(String s) => s;

  static const pageSize = 30;
  static const searchPause = Duration(milliseconds: 300);

  MonthPeriod get period => _period.value;

  List<LedgerMovement>? _ledger;
  MonthPeriod? _ledgerPeriod;
  final _records = <TxRecord>[];
  TxPage? _lastPage;
  String _appliedSearch = '';
  Timer? _searchTimer;
  int _listRequest = 0;
  int _summaryRequest = 0;
  int _generation = 0;
  bool _disposed = false;

  /// First load: the filter options, the month's totals and the list.
  void start() {
    _loadOptions();
    _loadSummary();
    _loadList();
  }

  /// Pull-to-refresh: everything again, the current figures staying until the new ones arrive.
  Future<void> refresh() async {
    _ledger = null;
    if (options.value == null) _loadOptions();
    await Future.wait([_loadSummary(), _loadList()]);
  }

  // ------------------------------------------------------------ filters

  void setChip(TypeChip chip) {
    final f = filters.value;
    if (chip == f.chip) return;
    // A source belongs to income and a category to expenses; tags only to both.
    filters.value = f.copyWith(chip: chip, refId: () => null, instrumentId: chip.txKind == null ? () => null : null, tagIds: chip.txKind == null ? const [] : f.tagIds);
    _loadList();
  }

  void setSearch(String text) {
    filters.value = filters.value.copyWith(search: text);
    _searchTimer?.cancel();
    final trimmed = text.trim();
    if (trimmed == _appliedSearch) return;
    if (trimmed.isEmpty) return _applySearch('');
    _searchTimer = Timer(searchPause, () => _applySearch(trimmed));
  }

  void _applySearch(String text) {
    _appliedSearch = text;
    _loadList();
  }

  /// A wallet drops a chosen instrument of another wallet.
  void setWallet(int? id) {
    final f = filters.value;
    final instrument = options.value?.instruments.where((i) => i.id == f.instrumentId).firstOrNull;
    final keepInstrument = id == null || instrument == null || instrument.walletId == id;
    filters.value = f.copyWith(walletId: () => id, instrumentId: keepInstrument ? null : () => null);
    _loadList();
  }

  void setInstrument(int? id) {
    filters.value = filters.value.copyWith(instrumentId: () => id);
    _loadList();
  }

  /// A currency drops a chosen wallet of another currency.
  void setCurrency(String? currency) {
    final f = filters.value;
    final wallet = options.value?.wallets.where((w) => w.id == f.walletId).firstOrNull;
    final keepWallet = currency == null || wallet == null || wallet.currency == currency;
    filters.value = f.copyWith(currency: () => currency, walletId: keepWallet ? null : () => null);
    _loadList();
  }

  void setRef(int? id) {
    filters.value = filters.value.copyWith(refId: () => id);
    _loadList();
  }

  void setSubcategory(int? id) {
    filters.value = filters.value.copyWith(subcategoryId: () => id);
    _loadList();
  }

  void toggleTag(int id) {
    final tags = filters.value.tagIds;
    filters.value = filters.value.copyWith(tagIds: tags.contains(id) ? [for (final t in tags) if (t != id) t] : [...tags, id]);
    _loadList();
  }

  /// The sheet's «مسح»: wallet, currency, source/category and tags (the search stays).
  void clearSheetFilters() {
    final f = filters.value;
    if (f.count == 0) return;
    filters.value = TxFilters(chip: f.chip, search: f.search);
    _loadList();
  }

  /// «مسح الفلاتر»: the sheet's filters and the search.
  void clearAll() {
    _searchTimer?.cancel();
    _appliedSearch = '';
    filters.value = TxFilters(chip: filters.value.chip);
    _loadList();
  }

  // ------------------------------------------------------------ loading

  void _onPeriod() {
    _ledger = null;
    _loadSummary();
    _loadList();
  }

  Future<void> _loadOptions() async {
    try {
      final loaded = await _repository.fetchFilterOptions();
      if (!_disposed) options.value = loaded;
    } catch (_) {
      // The sheet shows what it has; the next refresh tries again.
    }
  }

  Future<void> _loadSummary() async {
    final request = ++_summaryRequest;
    final p = period;
    final shown = summary.value;
    summary.value = shown is SummaryReady ? SummaryReady(shown.totals, shown.period, stale: true) : const SummaryLoading();
    try {
      final totals = await _repository.fetchMonthTotals(year: p.year, month: p.month);
      if (!_disposed && request == _summaryRequest) summary.value = SummaryReady(totals, p);
    } catch (_) {
      if (!_disposed && request == _summaryRequest) summary.value = const SummaryFailed();
    }
  }

  void _showLoading() {
    final shown = results.value;
    results.value = shown is ResultsReady ? shown.copyWith(stale: true) : const ResultsLoading();
  }

  Future<void> _loadList() async {
    final request = ++_listRequest;
    final kind = filters.value.chip.txKind;
    final p = period;
    try {
      if (kind == null) {
        if (_ledger == null || _ledgerPeriod != p) {
          _showLoading();
          final ledger = await _repository.fetchLedger(year: p.year, month: p.month);
          if (_disposed || request != _listRequest) return;
          _ledger = ledger;
          _ledgerPeriod = p;
        }
        _showLedger();
      } else {
        _showLoading();
        final page = await _repository.fetchPage(_query(kind, p, 1));
        if (_disposed || request != _listRequest) return;
        _records
          ..clear()
          ..addAll(page.items);
        _lastPage = page;
        _showRecords(newSet: true);
      }
    } catch (error) {
      if (_disposed || request != _listRequest) return;
      results.value = ResultsFailed(error is TransactionsLoadFailure ? error.message : 'حدث خطأ غير متوقع');
    }
  }

  /// The next page of income / expenses, appended (lazy loading near the end of the list).
  Future<void> loadMore() async {
    final shown = results.value;
    final kind = filters.value.chip.txKind;
    final last = _lastPage;
    if (shown is! ResultsReady || kind == null || last == null || !shown.hasMore || shown.loadingMore || shown.stale) return;
    final request = _listRequest;
    results.value = shown.copyWith(loadingMore: true, loadMoreFailed: false);
    try {
      final page = await _repository.fetchPage(_query(kind, period, last.page + 1));
      if (_disposed || request != _listRequest) return;
      _records.addAll(page.items);
      _lastPage = page;
      _showRecords(newSet: false);
    } catch (_) {
      if (_disposed || request != _listRequest) return;
      final now = results.value;
      if (now is ResultsReady) results.value = now.copyWith(loadingMore: false, loadMoreFailed: true);
    }
  }

  /// After a failure: the whole list, or only the page that failed.
  void retry() {
    final shown = results.value;
    if (shown is ResultsReady && shown.loadMoreFailed) {
      loadMore();
    } else {
      _loadList();
    }
  }

  TxQuery _query(TxKind kind, MonthPeriod p, int page) {
    final f = filters.value;
    return TxQuery(
      kind: kind,
      year: p.year,
      month: p.month,
      walletId: f.walletId,
      currency: f.currency,
      refId: f.refId,
      subcategoryId: kind == TxKind.expense ? f.subcategoryId : null,
      instrumentId: f.instrumentId,
      search: _appliedSearch.isEmpty ? null : _appliedSearch,
      tagIds: f.tagIds,
      page: page,
      pageSize: pageSize,
    );
  }

  void _showRecords({required bool newSet}) {
    final page = _lastPage!;
    results.value = ResultsReady(
      groups: groupByDay([for (final r in _records) RecordItem(r)]),
      total: page.total,
      totals: page.totals,
      fromLedger: false,
      capped: false,
      hasMore: page.hasMore,
      generation: newSet ? ++_generation : _generation,
    );
  }

  void _showLedger() {
    final f = filters.value;
    final kinds = f.chip.ledgerKinds;
    final needle = foldText(_appliedSearch);
    final ledger = _ledger!;
    final items = <TxListItem>[
      for (final e in ledger)
        if ((kinds == null || kinds.contains(e.kind)) &&
            (f.walletId == null || e.walletId == f.walletId) &&
            (f.currency == null || e.currency == f.currency) &&
            (needle.isEmpty ||
                foldText('${translate(e.kind.label)} ${e.description ?? ''} ${e.walletName}').contains(needle) ||
                e.amount.formatAbs().replaceAll(',', '').contains(needle.replaceAll(',', ''))))
          MovementItem(e),
    ];
    results.value = ResultsReady(
      groups: groupByDay(items),
      total: items.length,
      totals: null,
      fromLedger: true,
      capped: ledger.length >= ledgerLimit,
      hasMore: false,
      generation: ++_generation,
    );
  }

  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    _period.removeListener(_onPeriod);
    filters.dispose();
    results.dispose();
    summary.dispose();
    options.dispose();
  }
}

/// Newest day first; each day keeps the order its items came in (newest first).
List<DayGroup> groupByDay(List<TxListItem> items) {
  final byDay = <DateTime, List<TxListItem>>{};
  for (final item in items) {
    final d = item.date;
    byDay.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(item);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final d in days) DayGroup(d, byDay[d]!)];
}

/// Search text, case- and Arabic-letter-variant-insensitive (web foldText).
String foldText(String s) => s.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه').trim();
