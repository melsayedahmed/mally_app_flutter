import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// Loans I gave (سلف — `/api/loans`) and debts I owe (ديون — `/api/debts`):
/// the same endpoints, the person on the other side named differently.
enum SettlementKind {
  loan('loans', 'borrowerName'),
  debt('debts', 'lenderName');

  const SettlementKind(this.path, this.personField);

  final String path;
  final String personField;
}

/// A debt can be an installment loan (قرض بالتقسيط) with a schedule.
enum DebtType { simple, installment }

/// One installment of a loan's schedule.
class LoanInstallment {
  const LoanInstallment({required this.id, required this.number, required this.dueDate, required this.principal, required this.interest, required this.fees, required this.amount, required this.paid, required this.remaining, required this.status, required this.editable});

  factory LoanInstallment.fromJson(Json j) => LoanInstallment(
        id: j['id'] as int? ?? 0,
        number: j['number'] as int,
        dueDate: j.day('dueDate'),
        principal: j.money('principal'),
        interest: j.money('interest'),
        fees: j.money('fees'),
        amount: j.money('amount'),
        paid: j.moneyOrNull('paid') ?? Money.zero,
        remaining: j.moneyOrNull('remaining') ?? j.money('amount'),
        status: j.str('status') ?? 'upcoming',
        editable: j['editable'] as bool? ?? false,
      );

  final int id;
  final int number;
  final DateTime dueDate;
  final Money principal;
  final Money interest;
  final Money fees;
  final Money amount;
  final Money paid;
  final Money remaining;

  /// upcoming · due · partial · paid · overdue
  final String status;
  final bool editable;
}

/// An installment loan's position (the server's loan summary).
class LoanPosition {
  const LoanPosition({required this.frequency, required this.interestMethod, required this.count, required this.paidCount, required this.totalInterest, required this.totalFees, required this.contractTotal, required this.paidTotal, required this.contractRemaining, required this.next, required this.overdueCount, required this.overdueAmount});

  factory LoanPosition.fromJson(Json j) => LoanPosition(
        frequency: j.str('frequency') ?? 'monthly',
        interestMethod: j.str('interestMethod') ?? 'none',
        count: j['count'] as int? ?? 0,
        paidCount: j['paidCount'] as int? ?? 0,
        totalInterest: j.money('totalInterest'),
        totalFees: j.money('totalFees'),
        contractTotal: j.money('contractTotal'),
        paidTotal: j.money('paidTotal'),
        contractRemaining: j.money('contractRemaining'),
        next: j['nextInstallment'] == null ? null : (number: j.obj('nextInstallment')['number'] as int, dueDate: j.obj('nextInstallment').day('dueDate'), amount: j.obj('nextInstallment').money('amount'), remaining: j.obj('nextInstallment').money('remaining')),
        overdueCount: j['overdueCount'] as int? ?? 0,
        overdueAmount: j.money('overdueAmount'),
      );

  final String frequency;
  final String interestMethod;
  final int count;
  final int paidCount;
  final Money totalInterest;
  final Money totalFees;
  final Money contractTotal;
  final Money paidTotal;
  final Money contractRemaining;
  final ({int number, DateTime dueDate, Money amount, Money remaining})? next;
  final int overdueCount;
  final Money overdueAmount;
}

class Repayment {
  const Repayment({required this.id, required this.date, required this.amount, required this.walletId, required this.walletName, required this.notes});

  factory Repayment.fromJson(Json j) => Repayment(id: j['id'] as int, date: j.day('date'), amount: j.money('amount'), walletId: j['walletId'] as int?, walletName: j.str('walletName'), notes: j.str('notes'));

  final int id;
  final DateTime date;
  final Money amount;

  /// Null: recorded without moving a wallet.
  final int? walletId;
  final String? walletName;
  final String? notes;
}

/// A loan or a debt with where it stands (the server works out settled, remaining and overdue).
class Settlement {
  const Settlement({
    required this.kind,
    required this.id,
    required this.date,
    required this.personName,
    required this.affectsWallet,
    required this.walletId,
    required this.walletName,
    required this.principal,
    required this.dueDate,
    required this.status,
    required this.notes,
    required this.settled,
    required this.remaining,
    required this.repaymentsCount,
    required this.settledPercent,
    required this.isOverdue,
    this.debtType = DebtType.simple,
    this.repaymentWalletId,
    this.loan,
    this.repayments = const [],
    this.installments = const [],
  });

  factory Settlement.fromJson(SettlementKind kind, Json j) => Settlement(
        kind: kind,
        id: j['id'] as int,
        date: j.day('date'),
        personName: j['personName'] as String,
        affectsWallet: j['affectsWallet'] as bool? ?? true,
        walletId: j['walletId'] as int?,
        walletName: j.str('walletName'),
        principal: j.money('principal'),
        dueDate: j.dayOrNull('dueDate'),
        status: j.str('status') ?? 'open',
        notes: j.str('notes'),
        settled: j.money('settled'),
        remaining: j.money('remaining'),
        repaymentsCount: j['repaymentsCount'] as int? ?? 0,
        settledPercent: j.str('settledPercent') ?? '0',
        isOverdue: j['isOverdue'] as bool? ?? false,
        debtType: j['debtType'] == 'installment' ? DebtType.installment : DebtType.simple,
        repaymentWalletId: j['repaymentWalletId'] as int?,
        loan: j['loan'] is Json ? LoanPosition.fromJson(j.obj('loan')) : null,
        repayments: [for (final r in j.list('repayments')) Repayment.fromJson(r)],
        installments: [for (final i in j.list('installments')) LoanInstallment.fromJson(i)],
      );

  final SettlementKind kind;
  final int id;
  final DateTime date;
  final String personName;
  final bool affectsWallet;
  final int? walletId;
  final String? walletName;
  final Money principal;
  final DateTime? dueDate;

  /// open · settled
  final String status;
  final String? notes;
  final Money settled;
  final Money remaining;
  final int repaymentsCount;
  final String settledPercent;
  final bool isOverdue;
  final DebtType debtType;
  final int? repaymentWalletId;
  final LoanPosition? loan;
  final List<Repayment> repayments;
  final List<LoanInstallment> installments;

  bool get isOpen => status == 'open';
}

class SettlementPage {
  const SettlementPage({required this.items, required this.total, required this.totalRemaining, required this.page, required this.pageSize});

  final List<Settlement> items;
  final int total;
  final Money totalRemaining;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;
}

/// Outstanding over all open records, and the selected month's flows.
class SettlementSummary {
  const SettlementSummary({required this.outstanding, required this.openCount, required this.overdueCount, required this.settledCount, required this.monthPrincipal, required this.monthRepaid});

  factory SettlementSummary.fromJson(Json j) {
    final period = j['period'] as Json? ?? const {};
    return SettlementSummary(
      outstanding: j.money('outstanding'),
      openCount: j['openCount'] as int? ?? 0,
      overdueCount: j['overdueCount'] as int? ?? 0,
      settledCount: j['settledCount'] as int? ?? 0,
      monthPrincipal: period.money('principal'),
      monthRepaid: period.money('repaid'),
    );
  }

  final Money outstanding;
  final int openCount;
  final int overdueCount;
  final int settledCount;
  final Money monthPrincipal;
  final Money monthRepaid;
}

/// An installment loan's terms (loanTermsSchema), as typed.
class LoanTermsDraft {
  const LoanTermsDraft({required this.firstDueDate, this.frequency = 'monthly', this.count, this.installmentAmount, this.interestMethod = 'none', this.rate, this.rateBasis, this.interestAmount, this.fees, this.feesTiming = 'first'});

  final DateTime firstDueDate;
  final String frequency;
  final int? count;
  final String? installmentAmount;

  /// none · fixed_amount · flat_rate · reducing_balance
  final String interestMethod;
  final String? rate;

  /// per_period · annual_nominal · annual_effective
  final String? rateBasis;
  final String? interestAmount;
  final String? fees;

  /// first · spread
  final String feesTiming;

  Json toJson() => {
        'firstDueDate': isoDay(firstDueDate),
        'frequency': frequency,
        'count': ?count,
        'installmentAmount': ?installmentAmount,
        'interestMethod': interestMethod,
        if (interestMethod == 'flat_rate' || interestMethod == 'reducing_balance') ...{'rate': rate, 'rateBasis': rateBasis ?? 'annual_nominal'},
        if (interestMethod == 'fixed_amount') 'interestAmount': interestAmount,
        'fees': ?fees,
        'feesTiming': feesTiming,
      };
}

/// The schedule terms give, before anything is recorded (`POST /api/debts/schedule-preview`).
class SchedulePreview {
  const SchedulePreview({required this.lines, required this.totalInterest, required this.totalFees, required this.total, required this.regularAmount});

  factory SchedulePreview.fromJson(Json j) => SchedulePreview(
        lines: [for (final l in j.list('lines')) LoanInstallment.fromJson(l)],
        totalInterest: j.money('totalInterest'),
        totalFees: j.money('totalFees'),
        total: j.money('total'),
        regularAmount: j.moneyOrNull('regularAmount'),
      );

  final List<LoanInstallment> lines;
  final Money totalInterest;
  final Money totalFees;
  final Money total;
  final Money? regularAmount;
}

/// What a loan / debt form sends.
class SettlementDraft {
  const SettlementDraft({required this.date, required this.personName, required this.principal, this.affectsWallet = true, this.walletId, this.dueDate, this.notes = '', this.debtType = DebtType.simple, this.terms, this.repaymentWalletId});

  final DateTime date;
  final String personName;
  final String principal;
  final bool affectsWallet;
  final int? walletId;
  final DateTime? dueDate;
  final String notes;
  final DebtType debtType;
  final LoanTermsDraft? terms;
  final int? repaymentWalletId;

  Json toJson(SettlementKind kind, {bool update = false}) => {
        'date': isoDay(date),
        kind.personField: personName.trim(),
        'principal': principal,
        'affectsWallet': affectsWallet,
        'walletId': affectsWallet ? walletId : null,
        'notes': notes.trim(),
        if (kind == SettlementKind.debt && !update) 'debtType': debtType.name,
        if (debtType == DebtType.simple) 'dueDate': dueDate == null ? null : isoDay(dueDate!),
        if (kind == SettlementKind.debt && debtType == DebtType.installment && !update) ...{'loan': terms?.toJson(), 'repaymentWalletId': repaymentWalletId},
      };
}

/// A repayment: a loan returned to me, or a debt I paid back.
class RepaymentDraft {
  const RepaymentDraft({required this.date, required this.amount, this.walletId, this.affectsWallet = true, this.notes = '', this.installmentId});

  final DateTime date;
  final String amount;
  final int? walletId;

  /// Debts only: recorded without moving a wallet.
  final bool affectsWallet;
  final String notes;

  /// An installment loan: the installment it pays.
  final int? installmentId;

  Json toJson(SettlementKind kind) => {
        'date': isoDay(date),
        'amount': amount,
        'notes': notes.trim(),
        if (kind == SettlementKind.debt) ...{'affectsWallet': affectsWallet, 'walletId': affectsWallet ? walletId : null, 'installmentId': ?installmentId} else 'walletId': walletId,
      };
}

abstract interface class SettlementsRepository {
  Future<SettlementSummary> summary(SettlementKind kind, {required int year, required int month});

  /// [status]: open · settled · null (all).
  Future<SettlementPage> list(SettlementKind kind, {String? status, String? search, int page = 1});

  Future<Settlement> get(SettlementKind kind, int id);

  Future<Settlement> create(SettlementKind kind, SettlementDraft draft, {required String requestId});

  Future<Settlement> update(SettlementKind kind, int id, SettlementDraft draft);

  Future<void> delete(SettlementKind kind, int id);

  Future<Settlement> addRepayment(SettlementKind kind, int id, RepaymentDraft draft, {required String requestId});

  Future<Settlement> deleteRepayment(SettlementKind kind, int id, int repaymentId);

  /// Corrects a payment (its date, amount, wallet, notes); the wallet follows it.
  Future<Settlement> updateRepayment(SettlementKind kind, int id, int repaymentId, RepaymentDraft draft);

  Future<SchedulePreview> previewSchedule({required String principal, required DateTime date, required LoanTermsDraft terms});

  /// Pays an installment loan off early from [walletId] (the server works out what is owed).
  Future<Settlement> settleLoan(int id, {required DateTime date, required int walletId, bool waiveFutureInterest = false});
}

class ApiSettlementsRepository implements SettlementsRepository {
  ApiSettlementsRepository(this._api);

  final ApiClient _api;

  @override
  Future<SettlementSummary> summary(SettlementKind kind, {required int year, required int month}) =>
      guardWrite(() async => SettlementSummary.fromJson(await _api.get('/${kind.path}/summary', query: {'year': year, 'month': month}) as Json));

  @override
  Future<SettlementPage> list(SettlementKind kind, {String? status, String? search, int page = 1}) => guardWrite(() async {
        final j = await _api.get('/${kind.path}', query: {'status': status, 'search': search, 'page': page, 'pageSize': 30, 'sortBy': 'date', 'sortDir': 'desc'}) as Json;
        return SettlementPage(items: [for (final s in j.list('items')) Settlement.fromJson(kind, s)], total: j['total'] as int, totalRemaining: j.money('totalRemaining'), page: j['page'] as int, pageSize: j['pageSize'] as int);
      });

  @override
  Future<Settlement> get(SettlementKind kind, int id) => guardWrite(() async => Settlement.fromJson(kind, await _api.get('/${kind.path}/$id') as Json));

  @override
  Future<Settlement> create(SettlementKind kind, SettlementDraft draft, {required String requestId}) =>
      guardWrite(() async => Settlement.fromJson(kind, await _api.post('/${kind.path}', {...draft.toJson(kind), 'requestId': requestId}) as Json));

  @override
  Future<Settlement> update(SettlementKind kind, int id, SettlementDraft draft) => guardWrite(() async {
        await _api.patch('/${kind.path}/$id', draft.toJson(kind, update: true));
        return get(kind, id);
      });

  @override
  Future<void> delete(SettlementKind kind, int id) => guardWrite(() => _api.delete('/${kind.path}/$id'));

  @override
  Future<Settlement> addRepayment(SettlementKind kind, int id, RepaymentDraft draft, {required String requestId}) =>
      guardWrite(() async => Settlement.fromJson(kind, await _api.post('/${kind.path}/$id/repayments', {...draft.toJson(kind), 'requestId': requestId}) as Json));

  @override
  Future<Settlement> deleteRepayment(SettlementKind kind, int id, int repaymentId) => guardWrite(() async {
        await _api.delete('/${kind.path}/$id/repayments/$repaymentId');
        return get(kind, id);
      });

  @override
  Future<Settlement> updateRepayment(SettlementKind kind, int id, int repaymentId, RepaymentDraft draft) => guardWrite(() async {
        final body = draft.toJson(kind)..remove('installmentId');
        await _api.patch('/${kind.path}/$id/repayments/$repaymentId', body);
        return get(kind, id);
      });

  @override
  Future<SchedulePreview> previewSchedule({required String principal, required DateTime date, required LoanTermsDraft terms}) =>
      guardWrite(() async => SchedulePreview.fromJson(await _api.post('/debts/schedule-preview', {'principal': principal, 'date': isoDay(date), 'loan': terms.toJson()}) as Json));

  @override
  Future<Settlement> settleLoan(int id, {required DateTime date, required int walletId, bool waiveFutureInterest = false}) => guardWrite(() async {
        await _api.post('/debts/$id/settle', {'date': isoDay(date), 'walletId': walletId, 'waiveFutureInterest': waiveFutureInterest, 'requestId': ApiClient.requestId()});
        return get(SettlementKind.debt, id);
      });
}
