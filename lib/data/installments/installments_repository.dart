import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// A payment assigned to one installment (paid from a wallet as a card repayment, or recorded without a wallet).
class LinePayment {
  const LinePayment({required this.id, required this.method, required this.date, required this.amount, required this.fromWalletId, required this.fromWalletName, required this.notes});

  factory LinePayment.fromJson(Json j) => LinePayment(
        id: j['id'] as int,
        method: j.str('method') ?? 'wallet',
        date: j.day('date'),
        amount: j.money('amount'),
        fromWalletId: j['fromWalletId'] as int?,
        fromWalletName: j.str('fromWalletName'),
        notes: j.str('notes'),
      );

  final int id;

  /// wallet · external
  final String method;
  final DateTime date;
  final Money amount;
  final int? fromWalletId;
  final String? fromWalletName;
  final String? notes;

  bool get isExternal => method == 'external';
}

/// A payment toward the card since the purchase (web plan.payments): what «ربط سداد موجود» picks from.
class PlanPayment {
  const PlanPayment({required this.method, required this.transferId, required this.date, required this.amount, required this.fromWalletName, required this.reversed, required this.lineId});

  factory PlanPayment.fromJson(Json j) => PlanPayment(
        method: j.str('method') ?? 'wallet',
        transferId: j['transferId'] as int?,
        date: j.day('date'),
        amount: j.money('amount'),
        fromWalletName: j.str('fromWalletName'),
        reversed: j['reversedAt'] != null,
        lineId: j['lineId'] as int?,
      );

  final String method;
  final int? transferId;
  final DateTime date;
  final Money amount;
  final String? fromWalletName;
  final bool reversed;

  /// The installment it pays first; null = the card applies it oldest due first.
  final int? lineId;
}

/// One installment of a card plan.
class PlanLine {
  const PlanLine({required this.id, required this.number, required this.kind, required this.billingDate, required this.dueDate, required this.principal, required this.interest, required this.fees, required this.amount, required this.paid, required this.remaining, required this.status, required this.locked, this.dueDateEditable = false, this.superseded = false, this.payments = const []});

  factory PlanLine.fromJson(Json j) => PlanLine(
        dueDateEditable: j['dueDateEditable'] as bool? ?? false,
        superseded: j['superseded'] as bool? ?? false,
        payments: [for (final p in j.list('payments')) LinePayment.fromJson(p)],
        id: j['id'] as int? ?? 0,
        number: j['number'] as int,
        kind: j.str('kind') ?? 'installment',
        billingDate: j.dayOrNull('billingDate'),
        dueDate: j.day('dueDate'),
        principal: j.money('principal'),
        interest: j.money('interest'),
        fees: j.money('fees'),
        amount: j.money('amount'),
        paid: j.moneyOrNull('paid') ?? Money.zero,
        remaining: j.moneyOrNull('remaining') ?? j.money('amount'),
        status: j.str('status') ?? 'upcoming',
        locked: j['locked'] as bool? ?? false,
      );

  final int id;
  final int number;

  /// installment · down_payment · …
  final String kind;
  final DateTime? billingDate;
  final DateTime dueDate;
  final Money principal;
  final Money interest;
  final Money fees;
  final Money amount;
  final Money paid;
  final Money remaining;

  /// upcoming · due · partial · paid · overdue · cancelled
  final String status;
  final bool locked;

  /// An unpaid installment not billed yet: its due date can be moved.
  final bool dueDateEditable;

  /// Replaced by a reschedule (kept for the record).
  final bool superseded;

  /// The payments assigned to this installment.
  final List<LinePayment> payments;

  bool get isPaid => status == 'paid' || status == 'cancelled';
}

/// A purchase paid in installments on a card (InstallmentPlan), every figure the server's.
class InstallmentPlan {
  const InstallmentPlan({
    required this.id,
    required this.cardId,
    required this.cardName,
    required this.currency,
    required this.description,
    required this.categoryId,
    required this.categoryName,
    required this.notes,
    required this.purchaseDate,
    required this.purchaseAmount,
    required this.downPayment,
    required this.financed,
    required this.totalInterest,
    required this.totalFees,
    required this.totalPayable,
    required this.count,
    required this.method,
    required this.status,
    required this.paidTotal,
    required this.remaining,
    required this.installmentsPaid,
    required this.overdue,
    required this.next,
    required this.finalDueDate,
    required this.canCancel,
    required this.cancelBlockedReason,
    this.lines = const [],
    this.payments = const [],
    this.rate,
    this.rateBasis,
  });

  factory InstallmentPlan.fromJson(Json j) => InstallmentPlan(
        id: j['id'] as int,
        cardId: j['cardId'] as int,
        cardName: j['cardName'] as String? ?? '',
        currency: j.str('currency') ?? 'EGP',
        description: j['description'] as String,
        categoryId: j['categoryId'] as int?,
        categoryName: j.str('categoryName'),
        notes: j.str('notes'),
        purchaseDate: j.day('purchaseDate'),
        purchaseAmount: j.money('purchaseAmount'),
        downPayment: j.money('downPayment'),
        financed: j.money('financed'),
        totalInterest: j.money('totalInterest'),
        totalFees: j.money('totalFees'),
        totalPayable: j.money('totalPayable'),
        count: j['count'] as int? ?? 0,
        method: j.str('method') ?? 'interest_free',
        status: j.str('status') ?? 'active',
        paidTotal: j.money('paidTotal'),
        remaining: j.money('remaining'),
        installmentsPaid: j['installmentsPaid'] as int? ?? 0,
        overdue: j.money('overdue'),
        next: j['next'] == null ? null : (number: j.obj('next')['number'] as int, dueDate: j.obj('next').day('dueDate'), amount: j.obj('next').money('amount')),
        finalDueDate: j.dayOrNull('finalDueDate'),
        canCancel: j['canCancel'] as bool? ?? false,
        cancelBlockedReason: j.str('cancelBlockedReason'),
        lines: [for (final l in j.list('lines')) PlanLine.fromJson(l)],
        payments: [for (final p in j.list('payments')) PlanPayment.fromJson(p)],
        rate: j.str('rate'),
        rateBasis: j.str('rateBasis'),
      );

  final int id;
  final int cardId;
  final String cardName;
  final String currency;
  final String description;
  final int? categoryId;
  final String? categoryName;
  final String? notes;
  final DateTime purchaseDate;
  final Money purchaseAmount;
  final Money downPayment;
  final Money financed;
  final Money totalInterest;
  final Money totalFees;
  final Money totalPayable;
  final int count;

  /// interest_free · fixed_charge · flat_rate · reducing_balance
  final String method;

  /// active · settled · cancelled
  final String status;
  final Money paidTotal;
  final Money remaining;
  final int installmentsPaid;
  final Money overdue;
  final ({int number, DateTime dueDate, Money amount})? next;
  final DateTime? finalDueDate;
  final bool canCancel;
  final String? cancelBlockedReason;
  final List<PlanLine> lines;
  final List<PlanPayment> payments;
  final String? rate;

  /// monthly · annual_nominal · annual_effective
  final String? rateBasis;

  bool get isActive => status == 'active';
}

/// The plans list filters (installmentPlansQuerySchema), as on the web page.
class PlanFilters {
  const PlanFilters({this.cardId, this.status, this.minCount, this.maxCount});

  final int? cardId;

  /// open · active · completed · settled · cancelled
  final String? status;
  final int? minCount;
  final int? maxCount;

  bool get isEmpty => cardId == null && status == null && minCount == null && maxCount == null;

  Map<String, Object?> toQuery() => {'cardId': ?cardId, 'status': ?status, 'minCount': ?minCount, 'maxCount': ?maxCount};
}

/// What «إعادة جدولة الأقساط القادمة» sends (installmentRescheduleSchema).
class RescheduleDraft {
  const RescheduleDraft({required this.count, required this.firstDueDate, required this.method, this.rate, this.rateBasis, this.financeCharge, this.reason = ''});

  final int count;
  final DateTime firstDueDate;
  final String method;
  final String? rate;
  final String? rateBasis;
  final String? financeCharge;
  final String reason;

  Json toJson() => {
        'count': count,
        'firstDueDate': isoDay(firstDueDate),
        'method': method,
        if (method == 'flat_rate' || method == 'reducing_balance') ...{'rate': rate, 'rateBasis': rateBasis ?? 'monthly'},
        if (method == 'fixed_charge') 'financeCharge': financeCharge,
        'reason': reason.trim(),
      };
}

class InstallmentsOverview {
  const InstallmentsOverview({required this.plans, required this.totals, required this.upcoming});

  final List<InstallmentPlan> plans;
  final List<({String currency, Money remaining, Money dueThisMonth, Money overdue, Money monthlyCommitment, int activePlans})> totals;
  final List<({int planId, int lineId, String description, String cardName, String currency, int number, DateTime dueDate, Money remaining, String status})> upcoming;
}

/// What the plan form sends (installmentPlanCreateSchema).
class PlanDraft {
  const PlanDraft({required this.description, required this.amount, required this.date, required this.categoryId, required this.count, required this.firstDueDate, this.method = 'interest_free', this.rate, this.rateBasis, this.financeCharge, this.downPayment = '0.00', this.fees = '0.00', this.limitImpact = 'full', this.notes = ''});

  final String description;
  final String amount;
  final DateTime date;
  final int categoryId;
  final int count;
  final DateTime firstDueDate;
  final String method;
  final String? rate;

  /// monthly · annual_nominal · annual_effective
  final String? rateBasis;
  final String? financeCharge;
  final String downPayment;
  final String fees;

  /// full (the whole purchase uses the limit) · billed (only billed installments do)
  final String limitImpact;
  final String notes;

  Json toJson() => {
        'description': description.trim(),
        'amount': amount,
        'date': isoDay(date),
        'categoryId': categoryId,
        'count': count,
        'firstDueDate': isoDay(firstDueDate),
        'method': method,
        if (method == 'flat_rate' || method == 'reducing_balance') ...{'rate': rate, 'rateBasis': rateBasis ?? 'monthly'},
        if (method == 'fixed_charge') 'financeCharge': financeCharge,
        'downPayment': downPayment,
        'fees': fees,
        'limitImpact': limitImpact,
        'notes': notes.trim(),
      };
}

/// What a plan's terms give (`…/installments/preview` → preview).
class PlanPreview {
  const PlanPreview({required this.financed, required this.totalInterest, required this.totalFees, required this.totalPayable, required this.regularAmount, required this.lines});

  factory PlanPreview.fromJson(Json j) => PlanPreview(
        financed: j.money('financed'),
        totalInterest: j.money('totalInterest'),
        totalFees: j.money('totalFees'),
        totalPayable: j.money('totalPayable'),
        regularAmount: j.moneyOrNull('regularAmount'),
        lines: [for (final l in j.list('lines')) PlanLine.fromJson(l)],
      );

  final Money financed;
  final Money totalInterest;
  final Money totalFees;
  final Money totalPayable;
  final Money? regularAmount;
  final List<PlanLine> lines;
}

/// The bank's quote for paying a plan off today.
class SettlementQuote {
  const SettlementQuote({required this.remainingPrincipal, required this.interestKept, required this.interestWaived, required this.feesKept, required this.total, required this.dueDate});

  factory SettlementQuote.fromJson(Json j) => SettlementQuote(
        remainingPrincipal: j.money('remainingPrincipal'),
        interestKept: j.money('interestKept'),
        interestWaived: j.money('interestWaived'),
        feesKept: j.money('feesKept'),
        total: j.money('total'),
        dueDate: j.dayOrNull('dueDate'),
      );

  final Money remainingPrincipal;
  final Money interestKept;
  final Money interestWaived;
  final Money feesKept;
  final Money total;
  final DateTime? dueDate;
}

abstract interface class InstallmentsRepository {
  Future<InstallmentsOverview> overview([PlanFilters filters = const PlanFilters()]);

  /// «تعديل بيانات الخطة»: the description, category and notes.
  Future<void> update(int planId, {required String description, required int categoryId, required String notes});

  /// «إعادة جدولة الأقساط القادمة»: the installments not billed yet get new terms.
  Future<void> reschedule(int planId, RescheduleDraft draft);

  /// Pays the plan from a wallet: the chosen installments ([lineIds]) or an [amount].
  Future<void> pay(int planId, {required int fromWalletId, required DateTime date, List<int> lineIds = const [], String? amount, required String requestId});

  /// What «التراجع عن تسجيل المقدم» would do, or why it can't.
  Future<Json> downPaymentUndoPreview(int planId);

  Future<void> undoDownPayment(int planId, String reason);

  /// Moves one unpaid installment not billed yet.
  Future<void> moveLineDueDate(int lineId, DateTime dueDate);

  /// Changes an installment's number (swaps with the one that has it).
  Future<void> renumberLine(int lineId, int number);

  /// Assigns a card repayment already recorded to this installment (no money moves).
  Future<void> assignLinePayment(int lineId, int transferId);

  /// Corrects one payment of an installment (its source, date or amount), keeping the old one with [reason].
  Future<void> correctLinePayment(int lineId, int paymentId, {required String reason, int? fromWalletId, required DateTime date, required String amount, String notes = '', required String requestId});

  Future<InstallmentPlan> get(int id);

  Future<PlanPreview> preview(int cardId, PlanDraft draft);

  Future<InstallmentPlan> create(int cardId, PlanDraft draft, {required String requestId});

  /// Pays one installment: from a wallet, or recorded without moving any wallet ([fromWalletId] null).
  Future<void> payLine(int lineId, {required DateTime date, int? fromWalletId, String? amount, required String requestId});

  /// Marks an installment unpaid again (its payments are reversed, kept with [reason]).
  Future<void> unpayLine(int lineId, String reason);

  Future<SettlementQuote> settlementQuote(int planId, DateTime date);

  Future<void> settle(int planId, {required DateTime date, int? fromWalletId, required String requestId});

  Future<void> cancel(int planId, String reason);

  Future<Json> deletePreview(int planId);

  Future<void> delete(int planId, String reason);
}

class ApiInstallmentsRepository implements InstallmentsRepository {
  ApiInstallmentsRepository(this._api);

  final ApiClient _api;

  @override
  Future<void> update(int planId, {required String description, required int categoryId, required String notes}) =>
      guardWrite(() => _api.put('/credit-cards/installments/$planId', {'description': description.trim(), 'categoryId': categoryId, 'notes': notes.trim()}));

  @override
  Future<void> reschedule(int planId, RescheduleDraft draft) => guardWrite(() => _api.post('/credit-cards/installments/$planId/reschedule', draft.toJson()));

  @override
  Future<void> pay(int planId, {required int fromWalletId, required DateTime date, List<int> lineIds = const [], String? amount, required String requestId}) =>
      guardWrite(() => _api.post('/credit-cards/installments/$planId/pay', {'fromWalletId': fromWalletId, 'date': isoDay(date), 'lineIds': lineIds, 'amount': amount, 'requestId': requestId}));

  @override
  Future<Json> downPaymentUndoPreview(int planId) => guardWrite(() async => await _api.get('/credit-cards/installments/$planId/down-payment-undo') as Json);

  @override
  Future<void> undoDownPayment(int planId, String reason) => guardWrite(() => _api.post('/credit-cards/installments/$planId/down-payment-undo', {'reason': reason.trim()}));

  @override
  Future<void> moveLineDueDate(int lineId, DateTime dueDate) => guardWrite(() => _api.put('/credit-cards/installment-lines/$lineId/due-date', {'dueDate': isoDay(dueDate)}));

  @override
  Future<void> renumberLine(int lineId, int number) => guardWrite(() => _api.put('/credit-cards/installment-lines/$lineId/number', {'number': number}));

  @override
  Future<void> assignLinePayment(int lineId, int transferId) => guardWrite(() => _api.post('/credit-cards/installment-lines/$lineId/assign', {'transferId': transferId}));

  @override
  Future<void> correctLinePayment(int lineId, int paymentId, {required String reason, int? fromWalletId, required DateTime date, required String amount, String notes = '', required String requestId}) =>
      guardWrite(() => _api.post('/credit-cards/installment-lines/$lineId/payments/$paymentId/correct', {
            'reason': reason.trim(),
            'method': fromWalletId == null ? 'external' : 'wallet',
            'fromWalletId': fromWalletId,
            'date': isoDay(date),
            'amount': amount,
            'notes': notes.trim(),
            'requestId': requestId,
          }));

  @override
  Future<InstallmentsOverview> overview([PlanFilters filters = const PlanFilters()]) => guardWrite(() async {
        final j = await _api.get('/credit-cards/installments', query: filters.toQuery()) as Json;
        return InstallmentsOverview(
          plans: [for (final p in j.list('plans')) InstallmentPlan.fromJson(p)],
          totals: [
            for (final t in j.list('totalsByCurrency'))
              (currency: t['currency'] as String, remaining: t.money('remaining'), dueThisMonth: t.money('dueThisMonth'), overdue: t.money('overdue'), monthlyCommitment: t.money('monthlyCommitment'), activePlans: t['activePlans'] as int? ?? 0),
          ],
          upcoming: [
            for (final u in j.list('upcoming'))
              (
                planId: u['planId'] as int,
                lineId: u['lineId'] as int,
                description: u['description'] as String? ?? '',
                cardName: u['cardName'] as String? ?? '',
                currency: u.str('currency') ?? 'EGP',
                number: u['number'] as int? ?? 0,
                dueDate: u.day('dueDate'),
                remaining: u.moneyOrNull('remaining') ?? u.money('amount'),
                status: u.str('status') ?? 'upcoming',
              ),
          ],
        );
      });

  @override
  Future<InstallmentPlan> get(int id) => guardWrite(() async => InstallmentPlan.fromJson(await _api.get('/credit-cards/installments/$id') as Json));

  @override
  Future<PlanPreview> preview(int cardId, PlanDraft draft) => guardWrite(() async => PlanPreview.fromJson((await _api.post('/credit-cards/$cardId/installments/preview', draft.toJson()) as Json).obj('preview')));

  @override
  Future<InstallmentPlan> create(int cardId, PlanDraft draft, {required String requestId}) => guardWrite(() async {
        final j = await _api.post('/credit-cards/$cardId/installments', {...draft.toJson(), 'requestId': requestId}) as Json;
        return InstallmentPlan.fromJson(j['plan'] is Json ? j.obj('plan') : j);
      });

  @override
  Future<void> payLine(int lineId, {required DateTime date, int? fromWalletId, String? amount, required String requestId}) => guardWrite(() => _api.post('/credit-cards/installment-lines/$lineId/pay', {
        'method': fromWalletId == null ? 'external' : 'wallet',
        'fromWalletId': fromWalletId,
        'date': isoDay(date),
        'amount': ?amount,
        'requestId': requestId,
      }));

  @override
  Future<void> unpayLine(int lineId, String reason) => guardWrite(() => _api.post('/credit-cards/installment-lines/$lineId/unpay', {'reason': reason.trim()}));

  @override
  Future<SettlementQuote> settlementQuote(int planId, DateTime date) => guardWrite(() async => SettlementQuote.fromJson(await _api.post('/credit-cards/installments/$planId/settle/preview', {'date': isoDay(date)}) as Json));

  @override
  Future<void> settle(int planId, {required DateTime date, int? fromWalletId, required String requestId}) =>
      guardWrite(() => _api.post('/credit-cards/installments/$planId/settle', {'date': isoDay(date), 'fromWalletId': fromWalletId, 'requestId': requestId}));

  @override
  Future<void> cancel(int planId, String reason) => guardWrite(() => _api.post('/credit-cards/installments/$planId/cancel', {'reason': reason.trim()}));

  @override
  Future<Json> deletePreview(int planId) => guardWrite(() async => await _api.get('/credit-cards/installments/$planId/delete-preview') as Json);

  @override
  Future<void> delete(int planId, String reason) => guardWrite(() => _api.post('/credit-cards/installments/$planId/delete', {'reason': reason.trim()}));
}
