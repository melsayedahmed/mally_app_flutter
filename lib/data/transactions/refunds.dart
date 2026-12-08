import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// Refunds of an expense (P1·S11, as the server's P1·S10 and the web): money given back for something bought. The
/// wallet it came into gains it and spending falls by it in the expense's category, in the month the money came;
/// income never counts it. All refunds of an expense never exceed it nor come before it; the wallet is in the
/// expense's currency and is not a credit card. The server checks every rule again.

class ExpenseRefund {
  const ExpenseRefund({required this.id, required this.expenseId, required this.walletId, required this.walletName, required this.currency, required this.date, required this.amount, this.instrumentName, this.notes});

  factory ExpenseRefund.fromJson(Json j) => ExpenseRefund(
        id: j['id'] as int,
        expenseId: j['expenseId'] as int,
        walletId: j['walletId'] as int,
        walletName: j['walletName'] as String? ?? '',
        currency: j.str('currency') ?? 'EGP',
        date: j.day('date'),
        amount: j.money('amount'),
        instrumentName: j.str('instrumentName'),
        notes: j.str('notes'),
      );

  final int id;
  final int expenseId;
  final int walletId;
  final String walletName;
  final String currency;
  final DateTime date;
  final Money amount;
  final String? instrumentName;
  final String? notes;
}

/// An expense's refunds with what can still be refunded (ExpenseRefunds).
class ExpenseRefunds {
  const ExpenseRefunds({required this.expenseId, required this.expenseAmount, required this.refunded, required this.remaining, required this.refunds, this.notRefundable});

  factory ExpenseRefunds.fromJson(Json j) => ExpenseRefunds(
        expenseId: j['expenseId'] as int,
        expenseAmount: j.money('expenseAmount'),
        refunded: j.money('refunded'),
        remaining: j.money('remaining'),
        notRefundable: j.str('notRefundable'),
        refunds: [for (final r in j.list('refunds')) ExpenseRefund.fromJson(r)],
      );

  final int expenseId;
  final Money expenseAmount;
  final Money refunded;
  final Money remaining;

  /// Why this expense can't take a refund (Arabic, from the server); null when it can.
  final String? notRefundable;
  final List<ExpenseRefund> refunds;

  bool get canRefund => notRefundable == null && remaining.isPositive;
}

/// A new refund's own checks (refundProblem): an Arabic key, or null.
String? refundProblem({required Money remaining, required DateTime expenseDate, required Money amount, required DateTime date}) {
  if (amount > remaining) return 'مجموع الاستردادات لا يتجاوز مبلغ المصروف';
  if (date.isBefore(expenseDate)) return 'تاريخ الاسترداد لا يكون قبل تاريخ المصروف';
  return null;
}

/// Where a refund can come into: an active wallet in the expense's currency, never a credit card.
List<Wallet> refundWallets(List<Wallet> wallets, String currency) => [for (final w in wallets) if (w.status == 'active' && !w.isCreditCard && w.currency == currency) w];

class RefundInput {
  const RefundInput({required this.walletId, required this.date, required this.amount, this.notes = ''});

  final int walletId;
  final DateTime date;
  final String amount;
  final String notes;

  Json toJson({String? requestId}) => {
        'walletId': walletId,
        'date': isoDay(date),
        'amount': amount.trim(),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        'requestId': ?requestId,
      };
}

abstract interface class RefundsRepository {
  Future<ExpenseRefunds> list(int expenseId);

  /// A retried request with the same [requestId] records it once.
  Future<ExpenseRefund> create(int expenseId, RefundInput input, {required String requestId});

  Future<void> remove(int id);
}

class ApiRefundsRepository implements RefundsRepository {
  ApiRefundsRepository(this._api);

  final ApiClient _api;

  @override
  Future<ExpenseRefunds> list(int expenseId) => guardWrite(() async => ExpenseRefunds.fromJson(await _api.get('/expenses/$expenseId/refunds') as Json));

  @override
  Future<ExpenseRefund> create(int expenseId, RefundInput input, {required String requestId}) =>
      guardWrite(() async => ExpenseRefund.fromJson(await _api.post('/expenses/$expenseId/refunds', input.toJson(requestId: requestId)) as Json));

  @override
  Future<void> remove(int id) => guardWrite(() async {
        await _api.delete('/refunds/$id');
      });
}

/// No refunds (an older server, or the demo): nothing to list; a refund says it isn't available.
class UnavailableRefundsRepository implements RefundsRepository {
  const UnavailableRefundsRepository();

  static const _unavailable = WriteFailure(message: 'هذه الخاصية غير متاحة حالياً');

  @override
  Future<ExpenseRefunds> list(int expenseId) async => throw _unavailable;

  @override
  Future<ExpenseRefund> create(int expenseId, RefundInput input, {required String requestId}) async => throw _unavailable;

  @override
  Future<void> remove(int id) async => throw _unavailable;
}
