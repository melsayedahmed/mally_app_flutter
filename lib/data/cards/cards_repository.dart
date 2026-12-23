import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// Where a credit card stands — every figure is the server's (CreditCardFigures).
class CardFigures {
  const CardFigures({required this.limit, required this.outstanding, required this.creditBalance, required this.available, required this.overLimit, required this.utilizationPercent, required this.overdue, required this.dueTotal, required this.unbilled, required this.scheduledInstallments, required this.nextDue, required this.status});

  factory CardFigures.fromJson(Json j) => CardFigures(
        limit: j.money('limit'),
        outstanding: j.money('outstanding'),
        creditBalance: j.money('creditBalance'),
        available: j.money('available'),
        overLimit: j.money('overLimit'),
        utilizationPercent: j.str('utilizationPercent') ?? '0',
        overdue: j.money('overdue'),
        dueTotal: j.money('dueTotal'),
        unbilled: j.money('unbilled'),
        scheduledInstallments: j.money('scheduledInstallments'),
        nextDue: j['nextDue'] == null ? null : (date: j.obj('nextDue').day('date'), amount: j.obj('nextDue').money('amount')),
        status: j.str('status') ?? 'clear',
      );

  final Money limit;
  final Money outstanding;

  /// Overpaid: the bank owes it back.
  final Money creditBalance;
  final Money available;
  final Money overLimit;
  final String utilizationPercent;
  final Money overdue;
  final Money dueTotal;
  final Money unbilled;
  final Money scheduledInstallments;
  final ({DateTime date, Money amount})? nextDue;

  /// clear · upcoming · due_soon · due_today · overdue …
  final String status;
}

/// What is due and when (a statement, the unbilled purchases, an installment).
class CardObligation {
  const CardObligation({required this.kind, required this.dueDate, required this.amount, required this.paid, required this.remaining, required this.status, required this.daysUntil, required this.label});

  factory CardObligation.fromJson(Json j) => CardObligation(
        kind: j.str('kind') ?? '',
        dueDate: j.day('dueDate'),
        amount: j.money('amount'),
        paid: j.moneyOrNull('paid') ?? Money.zero,
        remaining: j.money('remaining'),
        status: j.str('status') ?? '',
        daysUntil: j['daysUntil'] as int? ?? 0,
        label: j.str('label'),
      );

  /// statement · unbilled · installment …
  final String kind;
  final DateTime dueDate;
  final Money amount;
  final Money paid;
  final Money remaining;
  final String status;
  final int daysUntil;
  final String? label;
}

/// A purchase (or another charge) on the card.
class CardCharge {
  const CardCharge({required this.sourceId, required this.date, required this.amount, required this.description, required this.categoryName, required this.isPurchase, required this.locked, required this.installmentPlanId});

  factory CardCharge.fromJson(Json j) => CardCharge(
        sourceId: j['sourceId'] as int,
        date: j.day('date'),
        amount: j.money('amount'),
        description: j.str('description'),
        categoryName: j.str('categoryName'),
        isPurchase: j['isPurchase'] as bool? ?? false,
        locked: j['locked'] as bool? ?? false,
        installmentPlanId: j['installmentPlanId'] as int?,
      );

  final int sourceId;
  final DateTime date;
  final Money amount;
  final String? description;
  final String? categoryName;
  final bool isPurchase;

  /// Part of a statement or a plan: managed there, not deletable here.
  final bool locked;
  final int? installmentPlanId;
}

/// A payment into the card.
class CardCredit {
  const CardCredit({required this.sourceId, required this.date, required this.amount, required this.description, required this.fromWalletName, required this.isRepayment, required this.canReverse, required this.reverseBlockedReason});

  factory CardCredit.fromJson(Json j) => CardCredit(
        sourceId: j['sourceId'] as int,
        date: j.day('date'),
        amount: j.money('amount'),
        description: j.str('description'),
        fromWalletName: j.str('fromWalletName'),
        isRepayment: j['isRepayment'] as bool? ?? false,
        canReverse: j['canReverse'] as bool? ?? false,
        reverseBlockedReason: j.str('reverseBlockedReason'),
      );

  final int sourceId;
  final DateTime date;
  final Money amount;
  final String? description;
  final String? fromWalletName;
  final bool isRepayment;
  final bool canReverse;
  final String? reverseBlockedReason;
}

class CardStatementRef {
  const CardStatementRef({required this.id, required this.closingDate, required this.dueDate, required this.total, required this.remaining, required this.status});

  factory CardStatementRef.fromJson(Json j) => CardStatementRef(
        id: j['id'] as int,
        closingDate: j.dayOrNull('closingDate') ?? j.dayOrNull('periodEnd') ?? j.day('dueDate'),
        dueDate: j.day('dueDate'),
        total: j.moneyOrNull('balance') ?? j.moneyOrNull('total') ?? j.moneyOrNull('amount') ?? Money.zero,
        remaining: j.moneyOrNull('remaining') ?? Money.zero,
        status: j.str('status') ?? '',
      );

  final int id;
  final DateTime closingDate;
  final DateTime dueDate;
  final Money total;
  final Money remaining;
  final String status;
}

/// A credit card with its settings, figures and (in detail) its activity.
class CreditCard {
  const CreditCard({
    required this.id,
    required this.walletId,
    required this.currency,
    required this.name,
    required this.issuer,
    required this.lastFour,
    required this.creditLimit,
    required this.repaymentMode,
    required this.repaymentDays,
    required this.statementClosingDay,
    required this.dueRule,
    required this.paymentDueDays,
    required this.paymentDueDay,
    required this.minPaymentType,
    required this.minPaymentValue,
    required this.overLimitPolicy,
    required this.notes,
    required this.status,
    required this.openingDate,
    required this.figures,
    required this.paidTotal,
    this.raw = const {},
    this.obligations = const [],
    this.statements = const [],
    this.charges = const [],
    this.credits = const [],
  });

  factory CreditCard.fromJson(Json j) => CreditCard(
        id: j['id'] as int,
        walletId: j['walletId'] as int,
        currency: j.str('currency') ?? 'EGP',
        name: j['name'] as String,
        issuer: j.str('issuer'),
        lastFour: j.str('lastFour'),
        creditLimit: j.money('creditLimit'),
        repaymentMode: j.str('repaymentMode') ?? 'statement',
        repaymentDays: j['repaymentDays'] as int?,
        statementClosingDay: j['statementClosingDay'] as int?,
        dueRule: j.str('dueRule'),
        paymentDueDays: j['paymentDueDays'] as int?,
        paymentDueDay: j['paymentDueDay'] as int?,
        minPaymentType: j.str('minPaymentType') ?? 'none',
        minPaymentValue: j.str('minPaymentValue'),
        overLimitPolicy: j.str('overLimitPolicy') ?? 'block',
        notes: j.str('notes'),
        status: j.str('status') ?? 'active',
        openingDate: j.day('openingDate'),
        figures: CardFigures.fromJson(j.obj('figures')),
        paidTotal: j.moneyOrNull('paidTotal') ?? Money.zero,
        raw: j,
        obligations: [for (final o in j.list('obligations')) CardObligation.fromJson(o)],
        statements: [for (final s in j.list('statements')) CardStatementRef.fromJson(s)],
        charges: [for (final c in j.list('charges')) CardCharge.fromJson(c)],
        credits: [for (final c in j.list('credits')) CardCredit.fromJson(c)],
      );

  final int id;

  /// The card's own ledger wallet (purchases are its expenses, payments its transfers in).
  final int walletId;
  final String currency;
  final String name;
  final String? issuer;
  final String? lastFour;
  final Money creditLimit;

  /// statement · purchase_days
  final String repaymentMode;
  final int? repaymentDays;
  final int? statementClosingDay;
  final String? dueRule;
  final int? paymentDueDays;
  final int? paymentDueDay;
  final String minPaymentType;
  final String? minPaymentValue;
  final String overLimitPolicy;
  final String? notes;

  /// active · disabled · archived
  final String status;
  final DateTime openingDate;
  final CardFigures figures;
  final Money paidTotal;

  /// The settings exactly as the server sent them (kept on edit).
  final Json raw;
  final List<CardObligation> obligations;
  final List<CardStatementRef> statements;
  final List<CardCharge> charges;
  final List<CardCredit> credits;

  bool get isActive => status == 'active';

  // The card's look (set on the web or in the card form): a preset or #rrggbb, an accent, the network, how the number shows.
  String? get nickname => raw.str('nickname');
  String? get network => raw.str('network');
  String? get color => raw.str('color');
  String? get accentColor => raw.str('accentColor');
  String get numberDisplay => raw.str('numberDisplay') ?? 'last_four';
}

/// The cards page: every card, totals per currency, and the coming dues.
class CardsOverview {
  const CardsOverview({required this.cards, required this.deleted, required this.totals, required this.calendar});

  final List<CreditCard> cards;
  final List<CreditCard> deleted;

  /// Per currency: limit, outstanding, available, due now, overdue.
  final List<({String currency, Money limit, Money outstanding, Money available, Money dueNow, Money overdue})> totals;
  final List<({int cardId, String cardName, String currency, DateTime dueDate, Money remaining, int daysUntil, String status})> calendar;
}

/// What a card form sends (creditCardCreateSchema / creditCardUpdateSchema).
class CardDraft {
  const CardDraft({
    required this.name,
    required this.creditLimit,
    required this.repaymentMode,
    this.issuer = '',
    this.lastFour = '',
    this.repaymentDays,
    this.statementClosingDay,
    this.dueRule = 'days_after_close',
    this.paymentDueDays,
    this.paymentDueDay,
    this.minPaymentType = 'none',
    this.minPaymentValue,
    this.overLimitPolicy = 'block',
    this.notes = '',
    this.openingDate,
    this.initialBalance = '0.00',
    this.look,
  });

  final String name;
  final String creditLimit;
  final String repaymentMode;
  final String issuer;
  final String lastFour;
  final int? repaymentDays;
  final int? statementClosingDay;
  final String dueRule;
  final int? paymentDueDays;
  final int? paymentDueDay;
  final String minPaymentType;
  final String? minPaymentValue;
  final String overLimitPolicy;
  final String notes;

  /// New cards: when tracking starts, and what was already owed then.
  final DateTime? openingDate;
  final String initialBalance;

  /// The card's look from the form (nickname, network, color, accentColor, numberDisplay); null keeps the stored one.
  final Json? look;

  Json toJson({required bool create, Json keep = const {}}) => {
        // Settings the phone form doesn't show (look, reminders, thresholds) stay as stored.
        for (final k in const ['nickname', 'network', 'color', 'accentColor', 'numberDisplay', 'reminderDays', 'utilizationThresholds', 'purchaseDayCounts'])
          if (keep[k] != null) k: keep[k],
        ...?look,
        'name': name.trim(),
        'issuer': issuer.trim(),
        'lastFour': lastFour.trim(),
        'creditLimit': creditLimit,
        'repaymentMode': repaymentMode,
        'repaymentDays': repaymentMode == 'purchase_days' ? repaymentDays : null,
        'statementClosingDay': repaymentMode == 'statement' ? statementClosingDay : null,
        'dueRule': repaymentMode == 'statement' ? dueRule : null,
        'paymentDueDays': repaymentMode == 'statement' && dueRule == 'days_after_close' ? paymentDueDays : null,
        'paymentDueDay': repaymentMode == 'statement' && dueRule == 'fixed_day' ? paymentDueDay : null,
        'minPaymentType': minPaymentType,
        'minPaymentValue': minPaymentType == 'none' ? null : minPaymentValue,
        'overLimitPolicy': overLimitPolicy,
        'notes': notes.trim(),
        if (create) ...{'openingDate': isoDay(openingDate ?? DateTime.now()), 'initialBalance': initialBalance},
      };
}

/// The card's settings as stored, to send back with one change (the card form's own fields; the rest kept by `keep`).
CardDraft cardDraftOf(CreditCard c, {String? lastFour}) => CardDraft(
      name: c.name,
      issuer: c.issuer ?? '',
      lastFour: lastFour ?? c.lastFour ?? '',
      creditLimit: c.creditLimit.formatAbs().replaceAll(',', ''),
      repaymentMode: c.repaymentMode,
      repaymentDays: c.repaymentDays,
      statementClosingDay: c.statementClosingDay,
      dueRule: c.dueRule ?? 'days_after_close',
      paymentDueDays: c.paymentDueDays,
      paymentDueDay: c.paymentDueDay,
      minPaymentType: c.minPaymentType,
      minPaymentValue: c.minPaymentValue,
      overLimitPolicy: c.overLimitPolicy,
      notes: c.notes ?? '',
    );

abstract interface class CardsRepository {
  Future<CardsOverview> overview();

  Future<CreditCard> get(int id);

  Future<CreditCard> create(CardDraft draft);

  Future<CreditCard> update(int id, CardDraft draft, {Json keep = const {}});

  /// active · disabled · archived
  Future<void> setStatus(int id, String status);

  /// What deleting would do (`mode`: keep_history / …, counts); then the delete.
  Future<Json> deletePreview(int id);

  Future<void> delete(int id);

  Future<void> restore(int id);

  /// [amount] is in the card's currency; [foreign] (server 0142): paid in another currency — `{amount, currency,
  /// rate}`, the card charged their conversion (the server works it out again).
  Future<void> addPurchase(int cardId, {required DateTime date, required String amount, required int categoryId, String description = '', String notes = '', required String requestId, Json? foreign});

  Future<void> deletePurchase(int cardId, int expenseId);

  Future<void> addRepayment(int cardId, {required int fromWalletId, required DateTime date, required String amount, String notes = '', String? exchangeRate, required String requestId});

  /// The payment stays in the history as reversed; the card owes it again.
  Future<void> reverseRepayment(int cardId, int transferId, {String reason = ''});

  Future<void> deleteRepayment(int cardId, int transferId);

  /// One statement: its charges, the installments billed on it and the credits after it closed.
  Future<Json> statement(int cardId, int statementId);
}

class ApiCardsRepository implements CardsRepository {
  ApiCardsRepository(this._api);

  final ApiClient _api;

  @override
  Future<CardsOverview> overview() => guardWrite(() async {
        final j = await _api.get('/credit-cards') as Json;
        return CardsOverview(
          cards: [for (final c in j.list('cards')) CreditCard.fromJson(c)],
          deleted: [for (final c in j.list('deletedCards')) CreditCard.fromJson(c)],
          totals: [
            for (final t in j.list('totalsByCurrency'))
              (currency: t['currency'] as String, limit: t.money('limit'), outstanding: t.money('outstanding'), available: t.money('available'), dueNow: t.money('dueNow'), overdue: t.money('overdue')),
          ],
          calendar: [
            for (final c in j.list('calendar'))
              (cardId: c['cardId'] as int, cardName: c['cardName'] as String, currency: c.str('currency') ?? 'EGP', dueDate: c.day('dueDate'), remaining: c.money('remaining'), daysUntil: c['daysUntil'] as int? ?? 0, status: c.str('status') ?? ''),
          ],
        );
      });

  @override
  Future<CreditCard> get(int id) => guardWrite(() async => CreditCard.fromJson(await _api.get('/credit-cards/$id') as Json));

  @override
  Future<CreditCard> create(CardDraft draft) => guardWrite(() async => CreditCard.fromJson(await _api.post('/credit-cards', draft.toJson(create: true)) as Json));

  @override
  Future<CreditCard> update(int id, CardDraft draft, {Json keep = const {}}) => guardWrite(() async {
        await _api.put('/credit-cards/$id', draft.toJson(create: false, keep: keep));
        return get(id);
      });

  @override
  Future<void> setStatus(int id, String status) => guardWrite(() => _api.post('/credit-cards/$id/status', {'status': status}));

  @override
  Future<Json> deletePreview(int id) => guardWrite(() async => await _api.get('/credit-cards/$id/delete-preview') as Json);

  @override
  Future<void> delete(int id) => guardWrite(() => _api.delete('/credit-cards/$id'));

  @override
  Future<void> restore(int id) => guardWrite(() => _api.post('/credit-cards/$id/restore'));

  @override
  Future<void> addPurchase(int cardId, {required DateTime date, required String amount, required int categoryId, String description = '', String notes = '', required String requestId, Json? foreign}) =>
      guardWrite(() => _api.post('/credit-cards/$cardId/purchases', {'date': isoDay(date), 'amount': amount, 'categoryId': categoryId, 'description': description.trim(), 'notes': notes.trim(), 'requestId': requestId, 'foreign': ?foreign}));

  @override
  Future<void> deletePurchase(int cardId, int expenseId) => guardWrite(() => _api.delete('/credit-cards/$cardId/purchases/$expenseId'));

  @override
  Future<void> addRepayment(int cardId, {required int fromWalletId, required DateTime date, required String amount, String notes = '', String? exchangeRate, required String requestId}) => guardWrite(() => _api.post('/credit-cards/$cardId/repayments', {
        'fromWalletId': fromWalletId,
        'date': isoDay(date),
        'amount': amount,
        'notes': notes.trim(),
        'requestId': requestId,
        if (exchangeRate != null) ...{'exchangeRate': exchangeRate, 'rateSide': 'custom'},
      }));

  @override
  Future<void> reverseRepayment(int cardId, int transferId, {String reason = ''}) => guardWrite(() => _api.post('/credit-cards/$cardId/repayments/$transferId/reverse', {'reason': reason.trim()}));

  @override
  Future<void> deleteRepayment(int cardId, int transferId) => guardWrite(() => _api.delete('/credit-cards/$cardId/repayments/$transferId'));

  @override
  Future<Json> statement(int cardId, int statementId) => guardWrite(() async => await _api.get('/credit-cards/$cardId/statements/$statementId') as Json);
}
