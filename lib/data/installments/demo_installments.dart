import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';
import 'installments_repository.dart';

/// DEMO: one invented interest-free plan in memory; paying an installment marks it paid.
/// Creating, settling, cancelling or deleting a plan needs the server.
class DemoInstallmentsRepository implements InstallmentsRepository {
  DemoInstallmentsRepository() {
    final now = DateTime.now();
    _lines = [
      for (var i = 1; i <= 6; i++)
        PlanLine(id: i, number: i, kind: 'installment', billingDate: null, dueDate: DateTime(now.year, now.month + i - 2, 14), principal: Money.parse('2000.00'), interest: Money.zero, fees: Money.zero, amount: Money.parse('2000.00'), paid: i <= 2 ? Money.parse('2000.00') : Money.zero, remaining: i <= 2 ? Money.zero : Money.parse('2000.00'), status: i <= 2 ? 'paid' : 'upcoming', locked: false),
    ];
  }

  late List<PlanLine> _lines;
  static const _refused = WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');

  InstallmentPlan _plan() {
    var paid = Money.zero;
    for (final l in _lines) {
      paid = paid + l.paid;
    }
    final total = Money.parse('12000.00');
    final next = _lines.where((l) => !l.isPaid).firstOrNull;
    return InstallmentPlan(
      id: 1,
      cardId: 1,
      cardName: 'فيزا البنك',
      currency: 'EGP',
      description: 'ثلاجة',
      categoryId: 6,
      categoryName: 'تسوق',
      notes: null,
      purchaseDate: DateTime.now().subtract(const Duration(days: 60)),
      purchaseAmount: total,
      downPayment: Money.zero,
      financed: total,
      totalInterest: Money.zero,
      totalFees: Money.zero,
      totalPayable: total,
      count: 6,
      method: 'interest_free',
      status: next == null ? 'settled' : 'active',
      paidTotal: paid,
      remaining: total - paid,
      installmentsPaid: _lines.where((l) => l.isPaid).length,
      overdue: Money.zero,
      next: next == null ? null : (number: next.number, dueDate: next.dueDate, amount: next.remaining),
      finalDueDate: _lines.last.dueDate,
      canCancel: false,
      cancelBlockedReason: null,
      lines: List.of(_lines),
    );
  }

  @override
  Future<InstallmentsOverview> overview([PlanFilters filters = const PlanFilters()]) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final p = _plan();
    return InstallmentsOverview(
      plans: [p],
      totals: [(currency: 'EGP', remaining: p.remaining, dueThisMonth: Money.zero, overdue: Money.zero, monthlyCommitment: Money.parse('2000.00'), activePlans: p.isActive ? 1 : 0)],
      upcoming: [
        for (final l in _lines.where((l) => !l.isPaid).take(3)) (planId: 1, lineId: l.id, description: p.description, cardName: p.cardName, currency: 'EGP', number: l.number, dueDate: l.dueDate, remaining: l.remaining, status: l.status),
      ],
    );
  }

  @override
  Future<InstallmentPlan> get(int id) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return _plan();
  }

  @override
  Future<PlanPreview> preview(int cardId, PlanDraft draft) async => throw _refused;

  @override
  Future<InstallmentPlan> create(int cardId, PlanDraft draft, {required String requestId}) async => throw _refused;

  @override
  Future<void> payLine(int lineId, {required DateTime date, int? fromWalletId, String? amount, required String requestId}) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    _lines = [
      for (final l in _lines)
        if (l.id == lineId) PlanLine(id: l.id, number: l.number, kind: l.kind, billingDate: l.billingDate, dueDate: l.dueDate, principal: l.principal, interest: l.interest, fees: l.fees, amount: l.amount, paid: l.amount, remaining: Money.zero, status: 'paid', locked: l.locked) else l,
    ];
  }

  @override
  Future<void> unpayLine(int lineId, String reason) async => throw _refused;

  @override
  Future<SettlementQuote> settlementQuote(int planId, DateTime date) async => throw _refused;

  @override
  Future<void> settle(int planId, {required DateTime date, int? fromWalletId, required String requestId}) async => throw _refused;

  @override
  Future<void> cancel(int planId, String reason) async => throw _refused;

  @override
  Future<Json> deletePreview(int planId) async => throw _refused;

  @override
  Future<void> delete(int planId, String reason) async => throw _refused;

  @override
  Future<void> update(int planId, {required String description, required int categoryId, required String notes}) async => throw _refused;

  @override
  Future<void> reschedule(int planId, RescheduleDraft draft) async => throw _refused;

  @override
  Future<void> pay(int planId, {required int fromWalletId, required DateTime date, List<int> lineIds = const [], String? amount, required String requestId}) async => throw _refused;

  @override
  Future<Json> downPaymentUndoPreview(int planId) async => throw _refused;

  @override
  Future<void> undoDownPayment(int planId, String reason) async => throw _refused;

  @override
  Future<void> moveLineDueDate(int lineId, DateTime dueDate) async => throw _refused;

  @override
  Future<void> renumberLine(int lineId, int number) async => throw _refused;

  @override
  Future<void> assignLinePayment(int lineId, int transferId) async => throw _refused;

  @override
  Future<void> correctLinePayment(int lineId, int paymentId, {required String reason, int? fromWalletId, required DateTime date, required String amount, String notes = '', required String requestId}) async => throw _refused;
}
