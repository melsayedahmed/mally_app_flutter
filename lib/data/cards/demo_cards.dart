import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';
import 'cards_repository.dart';

/// DEMO: one invented card in memory. Outstanding = purchases − payments,
/// available = limit − outstanding, as the server reports them. Never contacts the API.
class DemoCardsRepository implements CardsRepository {
  final _purchases = <CardCharge>[
    CardCharge(sourceId: 1, date: DateTime.now().subtract(const Duration(days: 6)), amount: Money.parse('2400.00'), description: 'موبايل', categoryName: 'تسوق', isPurchase: true, locked: false, installmentPlanId: null),
    CardCharge(sourceId: 2, date: DateTime.now().subtract(const Duration(days: 2)), amount: Money.parse('650.50'), description: 'مطعم', categoryName: 'مطاعم', isPurchase: true, locked: false, installmentPlanId: null),
  ];
  final _payments = <CardCredit>[
    CardCredit(sourceId: 10, date: DateTime.now().subtract(const Duration(days: 1)), amount: Money.parse('1000.00'), description: 'سداد بطاقة', fromWalletName: 'البنك', isRepayment: true, canReverse: true, reverseBlockedReason: null),
  ];
  int _next = 100;
  String _status = 'active';
  var _limit = Money.parse('20000.00');
  var _name = 'فيزا البنك';
  var _lastFour = '7310';

  Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 400));

  CreditCard _card() {
    var outstanding = Money.zero;
    for (final p in _purchases) {
      outstanding = outstanding + p.amount;
    }
    var paid = Money.zero;
    for (final c in _payments) {
      outstanding = outstanding - c.amount;
      paid = paid + c.amount;
    }
    final available = _limit - outstanding;
    final due = DateTime.now().add(const Duration(days: 18));
    return CreditCard(
      id: 1,
      walletId: 50,
      currency: 'EGP',
      name: _name,
      issuer: 'البنك الأهلي',
      lastFour: _lastFour,
      creditLimit: _limit,
      repaymentMode: 'statement',
      repaymentDays: null,
      statementClosingDay: 25,
      dueRule: 'days_after_close',
      paymentDueDays: 20,
      paymentDueDay: null,
      minPaymentType: 'none',
      minPaymentValue: null,
      overLimitPolicy: 'block',
      notes: null,
      status: _status,
      openingDate: DateTime(2026, 1, 1),
      figures: CardFigures(
        limit: _limit,
        outstanding: outstanding,
        creditBalance: Money.zero,
        available: available,
        overLimit: Money.zero,
        utilizationPercent: _limit.isZero ? '0' : ((outstanding.piasters * 10000 ~/ _limit.piasters) / 100).toStringAsFixed(2),
        overdue: Money.zero,
        dueTotal: Money.zero,
        unbilled: outstanding,
        scheduledInstallments: Money.zero,
        nextDue: outstanding.isPositive ? (date: due, amount: outstanding) : null,
        status: outstanding.isPositive ? 'upcoming' : 'clear',
      ),
      paidTotal: paid,
      obligations: [if (outstanding.isPositive) CardObligation(kind: 'unbilled', dueDate: due, amount: outstanding, paid: Money.zero, remaining: outstanding, status: 'upcoming', daysUntil: 18, label: null)],
      charges: List.of(_purchases.reversed),
      credits: List.of(_payments.reversed),
    );
  }

  @override
  Future<CardsOverview> overview() async {
    await _wait();
    final c = _card();
    return CardsOverview(
      cards: [c],
      deleted: const [],
      totals: [(currency: 'EGP', limit: c.figures.limit, outstanding: c.figures.outstanding, available: c.figures.available, dueNow: Money.zero, overdue: Money.zero)],
      calendar: [if (c.figures.nextDue != null) (cardId: 1, cardName: c.name, currency: 'EGP', dueDate: c.figures.nextDue!.date, remaining: c.figures.nextDue!.amount, daysUntil: 18, status: 'upcoming')],
    );
  }

  @override
  Future<CreditCard> get(int id) async {
    await _wait();
    return _card();
  }

  @override
  Future<CreditCard> create(CardDraft draft) async => throw const WriteFailure(message: 'إضافة بطاقة تحتاج الاتصال بالخادم');

  @override
  Future<CreditCard> update(int id, CardDraft draft, {Json keep = const {}}) async {
    await _wait();
    _name = draft.name.trim();
    _lastFour = draft.lastFour.trim();
    _limit = Money.parse(draft.creditLimit);
    return _card();
  }

  @override
  Future<void> setStatus(int id, String status) async => _status = status;

  @override
  Future<Json> deletePreview(int id) async => {'mode': 'keep_history', 'purchases': _purchases.length, 'payments': _payments.length};

  @override
  Future<void> delete(int id) async => throw const WriteFailure(message: 'حذف البطاقة يحتاج الاتصال بالخادم');

  @override
  Future<void> restore(int id) async {}

  @override
  Future<void> addPurchase(int cardId, {required DateTime date, required String amount, required int categoryId, String description = '', String notes = '', required String requestId, Json? foreign}) async {
    await _wait();
    final a = Money.parse(amount);
    if (a > _card().figures.available) throw const WriteFailure(message: 'المبلغ يتجاوز الحد المتاح للبطاقة', fields: {'amount': 'المبلغ يتجاوز الحد المتاح للبطاقة'});
    _purchases.add(CardCharge(sourceId: _next++, date: date, amount: a, description: description.trim().isEmpty ? null : description.trim(), categoryName: null, isPurchase: true, locked: false, installmentPlanId: null));
  }

  @override
  Future<void> deletePurchase(int cardId, int expenseId) async => _purchases.removeWhere((p) => p.sourceId == expenseId);

  @override
  Future<void> addRepayment(int cardId, {required int fromWalletId, required DateTime date, required String amount, String notes = '', String? exchangeRate, required String requestId}) async {
    await _wait();
    _payments.add(CardCredit(sourceId: _next++, date: date, amount: Money.parse(amount), description: 'سداد بطاقة', fromWalletName: 'كاش', isRepayment: true, canReverse: true, reverseBlockedReason: null));
  }

  @override
  Future<void> reverseRepayment(int cardId, int transferId, {String reason = ''}) async => _payments.removeWhere((p) => p.sourceId == transferId);

  @override
  Future<void> deleteRepayment(int cardId, int transferId) async => _payments.removeWhere((p) => p.sourceId == transferId);

  @override
  Future<Json> statement(int cardId, int statementId) async => throw const WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');
}
