import '../../core/api/json.dart';
import '../wallets/wallets_repository.dart';
import 'associations_repository.dart';

/// DEMO: one invented association (1.5 shares: a whole turn and a half turn),
/// read-only — paying, collecting and editing need the server's calculations.
class DemoAssociationsRepository implements AssociationsRepository {
  static const _refused = WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');

  Association _demo() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1, 1);
    String day(DateTime d) => isoDay(d);
    final Json j = {
      'id': 1,
      'name': 'جمعية العيلة',
      'organizerName': 'أم محمد',
      'frequency': 'monthly',
      'shares': '1.5',
      'shareAmount': '1000.00',
      'installmentAmount': '1500.00',
      'installmentsCount': 10,
      'startDate': day(start),
      'endDate': day(DateTime(start.year, start.month + 9, 1)),
      'status': 'active',
      'defaultWalletId': 1,
      'defaultWalletName': 'كاش',
      'currentInstallment': 2,
      'totalAmount': '15000.00',
      'paidAmount': '3000.00',
      'remainingAmount': '12000.00',
      'progressPercent': '20.00',
      'installmentsBehind': 0,
      'collectionAmount': '15000.00',
      'receivedAmount': '0.00',
      'remainingToReceive': '15000.00',
      'nextInstallment': {'number': 3, 'dueDate': day(DateTime(start.year, start.month + 2, 1)), 'amount': '1500.00', 'remainingAmount': '1500.00'},
      'action': {'kind': 'pay', 'amount': '1500.00', 'number': 3},
      'turns': [
        {'id': 1, 'turnNumber': 1, 'label': 'الحصة الأولى', 'periodNumber': 3, 'periodLabel': 'الشهر 3', 'date': day(DateTime(start.year, start.month + 2, 1)), 'weight': '1', 'amount': '10000.00', 'receivedAmount': '0.00', 'remainingAmount': '10000.00', 'status': 'upcoming', 'collection': 'pending'},
        {'id': 2, 'turnNumber': 2, 'label': 'الحصة الثانية (نصف حصة)', 'periodNumber': 8, 'periodLabel': 'الشهر 8', 'date': day(DateTime(start.year, start.month + 7, 1)), 'weight': '0.5', 'amount': '5000.00', 'receivedAmount': '0.00', 'remainingAmount': '5000.00', 'status': 'upcoming', 'collection': 'pending'},
      ],
      'timeline': [
        for (var i = 1; i <= 10; i++)
          {
            'number': i,
            'label': 'الشهر $i',
            'start': day(DateTime(start.year, start.month + i - 1, 1)),
            'paymentStatus': i <= 2 ? 'paid' : 'unpaid',
            'paidAmount': i <= 2 ? '1500.00' : '0.00',
            'remainingAmount': i <= 2 ? '0.00' : '1500.00',
            'isTurn': i == 3 || i == 8,
            'isCurrent': i == 2,
            if (i == 3) 'turn': {'label': 'الحصة الأولى'},
            if (i == 8) 'turn': {'label': 'الحصة الثانية (نصف حصة)'},
          },
      ],
      'payments': [
        {'id': 1, 'installmentNumber': 2, 'date': day(DateTime(now.year, now.month, 1)), 'amount': '1500.00', 'walletName': 'كاش', 'feeAmount': '0.00', 'canReverse': false},
      ],
      'payouts': <Json>[],
    };
    return Association.fromJson(j);
  }

  @override
  Future<List<Association>> list() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return [_demo()];
  }

  @override
  Future<Association> get(int id) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return _demo();
  }

  @override
  Future<Association> create(AssociationDraft draft) async => throw _refused;

  @override
  Future<Association> update(int id, AssociationDraft draft) async => throw _refused;

  @override
  Future<void> delete(int id) async => throw _refused;

  @override
  Future<Association> pay(int id, {required DateTime date, required int walletId, bool applyFee = true, int? instrumentId, required String requestId}) async => throw _refused;

  @override
  Future<void> reversePayment(int id, int paymentId, {String reason = ''}) async => throw _refused;

  @override
  Future<Association> collect(int id, int turnId, {required DateTime date, required int walletId, String? amount, required String requestId}) async => throw _refused;

  @override
  Future<void> deletePayout(int id, int payoutId) async => throw _refused;

  @override
  Future<void> updatePayment(int id, int paymentId, {required DateTime date, required int walletId, required bool applyFee, int? instrumentId, String notes = ''}) async => throw const WriteFailure(message: 'هذه العملية تحتاج الاتصال بالخادم');
}
