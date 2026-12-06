import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// One installment of a card plan.
class PlanLine {
  const PlanLine({required this.id, required this.number, required this.kind, required this.billingDate, required this.dueDate, required this.principal, required this.interest, required this.fees, required this.amount, required this.paid, required this.remaining, required this.status, required this.locked});

  factory PlanLine.fromJson(Json j) => PlanLine(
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

  bool get isActive => status == 'active';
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
  Future<InstallmentsOverview> overview();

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
  Future<InstallmentsOverview> overview() => guardWrite(() async {
        final j = await _api.get('/credit-cards/installments') as Json;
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
