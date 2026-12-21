import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';
import 'settlements_repository.dart';

/// DEMO: invented loans and debts in memory, worked out the way the server
/// does (settled = Σ repayments, remaining = principal − settled; settled at
/// zero). Simple debts only — installment loans need the server's schedule.
class DemoSettlementsRepository implements SettlementsRepository {
  DemoSettlementsRepository() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _add(SettlementKind.loan, 'أحمد', '800.00', DateTime(today.year, today.month, today.day - 20), due: DateTime(today.year, today.month, today.day + 10), repaid: ['200.00']);
    _add(SettlementKind.loan, 'منى', '1500.00', DateTime(today.year, today.month - 2, 3), due: DateTime(today.year, today.month, today.day - 5));
    _add(SettlementKind.debt, 'خالي محمود', '3000.00', DateTime(today.year, today.month - 1, 12), repaid: ['1000.00']);
  }

  final _records = <Settlement>[];
  int _nextId = 1;
  final _seen = <String, Settlement>{};

  Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 400));

  Settlement _with(Settlement s, {List<Repayment>? repayments, String? status}) {
    final reps = repayments ?? s.repayments;
    var settled = Money.zero;
    for (final r in reps) {
      settled = settled + r.amount;
    }
    final remaining = s.principal - settled;
    final now = DateTime.now();
    final percent = s.principal.isZero ? '0' : ((settled.piasters * 10000) ~/ s.principal.piasters / 100).toStringAsFixed(2);
    return Settlement(
      kind: s.kind,
      id: s.id,
      date: s.date,
      personName: s.personName,
      affectsWallet: s.affectsWallet,
      walletId: s.walletId,
      walletName: s.walletName,
      principal: s.principal,
      dueDate: s.dueDate,
      status: status ?? (remaining.isPositive ? 'open' : 'settled'),
      notes: s.notes,
      settled: settled,
      remaining: remaining,
      repaymentsCount: reps.length,
      settledPercent: percent,
      isOverdue: remaining.isPositive && s.dueDate != null && s.dueDate!.isBefore(DateTime(now.year, now.month, now.day)),
      repayments: reps,
    );
  }

  void _add(SettlementKind kind, String person, String principal, DateTime date, {DateTime? due, List<String> repaid = const []}) {
    final s = Settlement(kind: kind, id: _nextId++, date: date, personName: person, affectsWallet: true, walletId: 1, walletName: 'كاش', principal: Money.parse(principal), dueDate: due, status: 'open', notes: null, settled: Money.zero, remaining: Money.parse(principal), repaymentsCount: 0, settledPercent: '0', isOverdue: false);
    _records.add(_with(s, repayments: [for (final (i, a) in repaid.indexed) Repayment(id: i + 1, date: date.add(const Duration(days: 5)), amount: Money.parse(a), walletId: 1, walletName: 'كاش', notes: null)]));
  }

  Settlement _find(SettlementKind kind, int id) => _records.firstWhere((s) => s.kind == kind && s.id == id, orElse: () => throw const WriteFailure(message: 'السجل غير موجود — ربما حُذف', code: 'NOT_FOUND'));

  @override
  Future<SettlementSummary> summary(SettlementKind kind, {required int year, required int month}) async {
    await _wait();
    final mine = _records.where((s) => s.kind == kind);
    var outstanding = Money.zero;
    var principal = Money.zero;
    var repaid = Money.zero;
    for (final s in mine) {
      if (s.isOpen) outstanding = outstanding + s.remaining;
      if (s.date.year == year && s.date.month == month) principal = principal + s.principal;
      for (final r in s.repayments) {
        if (r.date.year == year && r.date.month == month) repaid = repaid + r.amount;
      }
    }
    return SettlementSummary(outstanding: outstanding, openCount: mine.where((s) => s.isOpen).length, overdueCount: mine.where((s) => s.isOverdue).length, settledCount: mine.where((s) => !s.isOpen).length, monthPrincipal: principal, monthRepaid: repaid);
  }

  @override
  Future<SettlementPage> list(SettlementKind kind, {String? status, String? search, int page = 1}) async {
    await _wait();
    final items = _records.where((s) => s.kind == kind && (status == null || s.status == status) && (search == null || s.personName.contains(search))).toList()..sort((a, b) => b.date.compareTo(a.date));
    var remaining = Money.zero;
    for (final s in items) {
      remaining = remaining + s.remaining;
    }
    return SettlementPage(items: items, total: items.length, totalRemaining: remaining, page: 1, pageSize: 100);
  }

  @override
  Future<Settlement> get(SettlementKind kind, int id) async {
    await _wait();
    return _find(kind, id);
  }

  Settlement _from(SettlementKind kind, int id, SettlementDraft d) => _with(Settlement(
        kind: kind,
        id: id,
        date: d.date,
        personName: d.personName.trim(),
        affectsWallet: d.affectsWallet,
        walletId: d.walletId,
        walletName: d.affectsWallet ? 'كاش' : null,
        principal: Money.parse(d.principal),
        dueDate: d.dueDate,
        status: 'open',
        notes: d.notes.trim().isEmpty ? null : d.notes.trim(),
        settled: Money.zero,
        remaining: Money.parse(d.principal),
        repaymentsCount: 0,
        settledPercent: '0',
        isOverdue: false,
      ));

  @override
  Future<Settlement> create(SettlementKind kind, SettlementDraft draft, {required String requestId}) async {
    await _wait();
    final seen = _seen[requestId];
    if (seen != null) return seen;
    if (draft.debtType == DebtType.installment) throw const WriteFailure(message: 'القروض بالتقسيط تحتاج الاتصال بالخادم');
    final s = _from(kind, _nextId++, draft);
    _records.add(s);
    return _seen[requestId] = s;
  }

  @override
  Future<Settlement> update(SettlementKind kind, int id, SettlementDraft draft) async {
    await _wait();
    final old = _find(kind, id);
    final s = _with(_from(kind, id, draft), repayments: old.repayments);
    _records[_records.indexOf(old)] = s;
    return s;
  }

  @override
  Future<void> delete(SettlementKind kind, int id) async {
    await _wait();
    _records.remove(_find(kind, id));
  }

  @override
  Future<Settlement> addRepayment(SettlementKind kind, int id, RepaymentDraft draft, {required String requestId}) async {
    await _wait();
    final old = _find(kind, id);
    final amount = Money.parse(draft.amount);
    if (amount > old.remaining) throw const WriteFailure(message: 'المبلغ أكبر من المتبقي', fields: {'amount': 'المبلغ أكبر من المتبقي'});
    final s = _with(old, repayments: [...old.repayments, Repayment(id: old.repayments.length + 100, date: draft.date, amount: amount, walletId: draft.walletId, walletName: draft.walletId == null ? null : 'كاش', notes: draft.notes.trim().isEmpty ? null : draft.notes)]);
    _records[_records.indexOf(old)] = s;
    return s;
  }

  @override
  Future<Settlement> updateRepayment(SettlementKind kind, int id, int repaymentId, RepaymentDraft draft) async => throw const WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');

  @override
  Future<Settlement> deleteRepayment(SettlementKind kind, int id, int repaymentId) async {
    await _wait();
    final old = _find(kind, id);
    final s = _with(old, repayments: [for (final r in old.repayments) if (r.id != repaymentId) r]);
    _records[_records.indexOf(old)] = s;
    return s;
  }

  @override
  Future<SchedulePreview> previewSchedule({required String principal, required DateTime date, required LoanTermsDraft terms}) async => throw const WriteFailure(message: 'القروض بالتقسيط تحتاج الاتصال بالخادم');

  @override
  Future<Settlement> settleLoan(int id, {required DateTime date, required int walletId, bool waiveFutureInterest = false}) async => throw const WriteFailure(message: 'القروض بالتقسيط تحتاج الاتصال بالخادم');
}
