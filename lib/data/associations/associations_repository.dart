import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// One collection turn (a whole share's pot, or half of it for a half share — «نص فرد»).
class AssociationTurn {
  const AssociationTurn({required this.id, required this.turnNumber, required this.label, required this.periodNumber, required this.periodLabel, required this.date, required this.weight, required this.amount, required this.received, required this.remaining, required this.status, required this.collection});

  factory AssociationTurn.fromJson(Json j) => AssociationTurn(
        id: j['id'] as int,
        turnNumber: j['turnNumber'] as int,
        label: j['label'] as String? ?? '',
        periodNumber: j['periodNumber'] as int?,
        periodLabel: j.str('periodLabel'),
        date: j.dayOrNull('date'),
        weight: j.str('weight') ?? '1',
        amount: j.money('amount'),
        received: j.moneyOrNull('receivedAmount') ?? Money.zero,
        remaining: j.moneyOrNull('remainingAmount') ?? j.money('amount'),
        status: j.str('status') ?? 'upcoming',
        collection: j.str('collection') ?? 'pending',
      );

  final int id;
  final int turnNumber;

  /// The server's label («الحصة الثانية (نصف حصة)») — interface text.
  final String label;
  final int? periodNumber;
  final String? periodLabel;
  final DateTime? date;

  /// "1" a whole turn, "0.5" a half turn.
  final String weight;
  final Money amount;
  final Money received;
  final Money remaining;
  final String status;
  final String collection;

  bool get isHalf => weight == '0.5';
  bool get collected => remaining.isZero;
}

/// One period of the association's calendar.
class AssociationPeriod {
  const AssociationPeriod({required this.number, required this.label, required this.start, required this.paymentStatus, required this.paid, required this.remaining, required this.isTurn, required this.isCurrent, required this.turnLabel});

  factory AssociationPeriod.fromJson(Json j) => AssociationPeriod(
        number: j['number'] as int,
        label: j['label'] as String? ?? '',
        start: j.day('start'),
        paymentStatus: j.str('paymentStatus') ?? 'unpaid',
        paid: j.moneyOrNull('paidAmount') ?? Money.zero,
        remaining: j.moneyOrNull('remainingAmount') ?? Money.zero,
        isTurn: j['isTurn'] as bool? ?? false,
        isCurrent: j['isCurrent'] as bool? ?? false,
        turnLabel: (j['turn'] as Json?)?.str('label'),
      );

  final int number;
  final String label;
  final DateTime start;

  /// paid · partial · unpaid · prior …
  final String paymentStatus;
  final Money paid;
  final Money remaining;
  final bool isTurn;
  final bool isCurrent;
  final String? turnLabel;
}

class AssociationPayment {
  const AssociationPayment({required this.id, required this.installmentNumber, required this.date, required this.amount, required this.walletName, required this.feeAmount, required this.reversed, required this.canReverse, required this.reverseBlockedReason, this.walletId, this.notes, this.applyFee = false, this.instrumentId});

  factory AssociationPayment.fromJson(Json j) => AssociationPayment(
        id: j['id'] as int,
        installmentNumber: j['installmentNumber'] as int? ?? 0,
        date: j.day('date'),
        amount: j.money('amount'),
        walletName: j.str('walletName'),
        feeAmount: j.moneyOrNull('feeAmount') ?? Money.zero,
        reversed: j['reversedAt'] != null,
        canReverse: j['canReverse'] as bool? ?? false,
        reverseBlockedReason: j.str('reverseBlockedReason'),
        walletId: j['walletId'] as int?,
        notes: j.str('notes'),
        applyFee: j['applyFee'] as bool? ?? false,
        instrumentId: j['instrumentId'] as int?,
      );

  final int id;
  final int? walletId;
  final String? notes;
  final bool applyFee;
  final int? instrumentId;
  final int installmentNumber;
  final DateTime date;
  final Money amount;
  final String? walletName;
  final Money feeAmount;
  final bool reversed;
  final bool canReverse;
  final String? reverseBlockedReason;
}

class AssociationPayout {
  const AssociationPayout({required this.id, required this.date, required this.amount, required this.walletName});

  factory AssociationPayout.fromJson(Json j) => AssociationPayout(id: j['id'] as int, date: j.day('date'), amount: j.money('amount'), walletName: j.str('walletName'));

  final int id;
  final DateTime date;
  final Money amount;
  final String? walletName;
}

/// An association (جمعية) with every figure worked out by the server.
class Association {
  const Association({
    required this.id,
    required this.name,
    required this.organizerName,
    required this.frequency,
    required this.shares,
    required this.shareAmount,
    required this.installmentAmount,
    required this.installmentsCount,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.notes,
    required this.defaultWalletId,
    required this.defaultWalletName,
    required this.monthDay1,
    required this.monthDay2,
    required this.currentInstallment,
    required this.totalAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.progressPercent,
    required this.installmentsBehind,
    required this.collectionAmount,
    required this.receivedAmount,
    required this.remainingToReceive,
    required this.next,
    required this.action,
    this.turns = const [],
    this.timeline = const [],
    this.payments = const [],
    this.payouts = const [],
  });

  factory Association.fromJson(Json j) {
    final next = j['nextInstallment'] as Json?;
    final action = j['action'] as Json?;
    return Association(
      id: j['id'] as int,
      name: j['name'] as String,
      organizerName: j.str('organizerName'),
      frequency: j.str('frequency') ?? 'monthly',
      shares: j.str('shares') ?? '1',
      shareAmount: j.moneyOrNull('shareAmount') ?? j.money('installmentAmount'),
      installmentAmount: j.money('installmentAmount'),
      installmentsCount: j['installmentsCount'] as int,
      startDate: j.day('startDate'),
      endDate: j.dayOrNull('endDate'),
      status: j.str('status') ?? 'active',
      notes: j.str('notes'),
      defaultWalletId: j['defaultWalletId'] as int?,
      defaultWalletName: j.str('defaultWalletName'),
      monthDay1: j['monthDay1'] as int?,
      monthDay2: j['monthDay2'] as int?,
      currentInstallment: j['currentInstallment'] as int? ?? 0,
      totalAmount: j.money('totalAmount'),
      paidAmount: j.money('paidAmount'),
      remainingAmount: j.money('remainingAmount'),
      progressPercent: j.str('progressPercent') ?? '0',
      installmentsBehind: j['installmentsBehind'] as int? ?? 0,
      collectionAmount: j.moneyOrNull('collectionAmount') ?? Money.zero,
      receivedAmount: j.moneyOrNull('receivedAmount') ?? Money.zero,
      remainingToReceive: j.moneyOrNull('remainingToReceive') ?? Money.zero,
      next: next == null ? null : (number: next['number'] as int, dueDate: next.day('dueDate'), amount: next.money('amount'), remaining: next.moneyOrNull('remainingAmount') ?? next.money('amount')),
      action: action == null ? null : (kind: action['kind'] as String? ?? '', amount: action.moneyOrNull('amount'), number: action['number'] as int?, turnId: action['turnId'] as int?),
      turns: [for (final t in j.list('turns')) AssociationTurn.fromJson(t)],
      timeline: [for (final t in j.list('timeline')) AssociationPeriod.fromJson(t)],
      payments: [for (final p in j.list('payments')) AssociationPayment.fromJson(p)],
      payouts: [for (final p in j.list('payouts')) AssociationPayout.fromJson(p)],
    );
  }

  final int id;
  final String name;
  final String? organizerName;

  /// monthly · semimonthly · biweekly · weekly
  final String frequency;

  /// Whole or half shares ("1.5").
  final String shares;
  final Money shareAmount;

  /// What you pay each period (shares × share amount).
  final Money installmentAmount;
  final int installmentsCount;
  final DateTime startDate;
  final DateTime? endDate;
  final String status;
  final String? notes;
  final int? defaultWalletId;
  final String? defaultWalletName;
  final int? monthDay1;
  final int? monthDay2;
  final int currentInstallment;
  final Money totalAmount;
  final Money paidAmount;
  final Money remainingAmount;
  final String progressPercent;
  final int installmentsBehind;

  /// Everything you will collect over your turns.
  final Money collectionAmount;
  final Money receivedAmount;
  final Money remainingToReceive;
  final ({int number, DateTime dueDate, Money amount, Money remaining})? next;

  /// What to do now: pay an installment, or collect a turn ([turnId]).
  final ({String kind, Money? amount, int? number, int? turnId})? action;
  final List<AssociationTurn> turns;
  final List<AssociationPeriod> timeline;
  final List<AssociationPayment> payments;
  final List<AssociationPayout> payouts;

  bool get isActive => status == 'active';
}

/// What an association form sends (associationCreateSchema / associationUpdateSchema).
class AssociationDraft {
  const AssociationDraft({required this.name, required this.frequency, required this.shares, required this.shareAmount, required this.installmentsCount, required this.startDate, required this.collectionTurns, this.currentInstallment = 0, this.organizerName = '', this.defaultWalletId, this.notes = '', this.monthDay1, this.monthDay2});

  final String name;
  final String frequency;
  final String shares;
  final String shareAmount;
  final int installmentsCount;
  final DateTime startDate;

  /// The period of each turn, in turn order (whole turns, then a half turn).
  final List<int> collectionTurns;

  /// Installments already paid before tracking started (no expense is recorded for them).
  final int currentInstallment;
  final String organizerName;
  final int? defaultWalletId;
  final String notes;
  final int? monthDay1;
  final int? monthDay2;

  Json toJson({bool update = false}) => {
        'name': name.trim(),
        'frequency': frequency,
        'shares': shares,
        'shareAmount': shareAmount,
        'installmentsCount': installmentsCount,
        'startDate': isoDay(startDate),
        'collectionTurns': collectionTurns,
        if (!update) 'currentInstallment': currentInstallment,
        'organizerName': organizerName.trim(),
        'defaultWalletId': defaultWalletId,
        'notes': notes.trim(),
        if (frequency == 'semimonthly') ...{'monthDay1': monthDay1, 'monthDay2': monthDay2},
      };
}

/// How many collection turns a number of shares gives (one per whole share, one for a half share).
int turnsFor(String shares) {
  final parts = shares.split('.');
  final whole = int.tryParse(parts.first) ?? 0;
  final half = parts.length > 1 && parts[1].startsWith('5');
  return whole + (half ? 1 : 0);
}

abstract interface class AssociationsRepository {
  Future<List<Association>> list();

  Future<Association> get(int id);

  Future<Association> create(AssociationDraft draft);

  Future<Association> update(int id, AssociationDraft draft);

  Future<void> delete(int id);

  /// Pays the next installment (its agreed amount) from [walletId]; [applyFee]: the fee on top — [instrumentId]'s own
  /// (InstaPay's) when that payment method has one, else the wallet's.
  Future<Association> pay(int id, {required DateTime date, required int walletId, bool applyFee = true, int? instrumentId, required String requestId});

  /// The payment is reversed (kept in the history with the reason).
  Future<void> reversePayment(int id, int paymentId, {String reason = ''});

  /// «تعديل الدفعة»: its date, wallet, payment method, fee and notes (the amount stays the installment's).
  Future<void> updatePayment(int id, int paymentId, {required DateTime date, required int walletId, required bool applyFee, int? instrumentId, String notes = ''});

  /// Collects a turn's pot (all that is left of it, or part) into [walletId].
  Future<Association> collect(int id, int turnId, {required DateTime date, required int walletId, String? amount, required String requestId});

  Future<void> deletePayout(int id, int payoutId);
}

class ApiAssociationsRepository implements AssociationsRepository {
  ApiAssociationsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Association>> list() => guardWrite(() async => [for (final a in (await _api.get('/associations') as List).cast<Json>()) Association.fromJson(a)]);

  @override
  Future<Association> get(int id) => guardWrite(() async => Association.fromJson(await _api.get('/associations/$id') as Json));

  @override
  Future<Association> create(AssociationDraft draft) => guardWrite(() async => Association.fromJson(await _api.post('/associations', draft.toJson()) as Json));

  @override
  Future<Association> update(int id, AssociationDraft draft) => guardWrite(() async {
        await _api.patch('/associations/$id', draft.toJson(update: true));
        return get(id);
      });

  @override
  Future<void> delete(int id) => guardWrite(() => _api.delete('/associations/$id'));

  @override
  Future<Association> pay(int id, {required DateTime date, required int walletId, bool applyFee = true, int? instrumentId, required String requestId}) => guardWrite(() async => Association.fromJson(
      await _api.post('/associations/$id/payments', {'date': isoDay(date), 'walletId': walletId, 'applyFee': applyFee, 'instrumentId': ?instrumentId, 'requestId': requestId}) as Json));

  @override
  Future<void> updatePayment(int id, int paymentId, {required DateTime date, required int walletId, required bool applyFee, int? instrumentId, String notes = ''}) =>
      guardWrite(() => _api.patch('/associations/$id/payments/$paymentId', {'date': isoDay(date), 'walletId': walletId, 'applyFee': applyFee, 'instrumentId': instrumentId, 'notes': notes.trim()}));

  @override
  Future<void> reversePayment(int id, int paymentId, {String reason = ''}) => guardWrite(() => _api.post('/associations/$id/payments/$paymentId/reverse', {'reason': reason.trim()}));

  @override
  Future<Association> collect(int id, int turnId, {required DateTime date, required int walletId, String? amount, required String requestId}) => guardWrite(() async {
        await _api.post('/associations/$id/turns/$turnId/collect', {'date': isoDay(date), 'walletId': walletId, 'amount': ?amount, 'requestId': requestId});
        return get(id);
      });

  @override
  Future<void> deletePayout(int id, int payoutId) => guardWrite(() => _api.delete('/associations/$id/payouts/$payoutId'));
}
