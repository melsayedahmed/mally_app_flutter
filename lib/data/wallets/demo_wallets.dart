import '../../core/money/money.dart';
import '../transactions/transaction_writes.dart';
import 'wallets_repository.dart';

/// DEMO: the demo account's wallets, in memory. Balances are invented
/// starting figures; a wallet's statement is the demo month's movements of it
/// with a running balance (as the server builds one). Never contacts the API.
class DemoWalletsRepository implements WalletsRepository {
  DemoWalletsRepository(this._months);

  final DemoMonthSource _months;
  int _nextId = 100;

  final _wallets = <Wallet>[
    Wallet(id: 1, name: 'كاش', type: WalletType.cash, currency: 'EGP', status: 'active', color: 0xFF0F766E, balance: Money.parse('6420.75'), openingBalance: Money.parse('2000.00'), openingDate: DateTime(2026, 1, 1), usageCount: 40),
    Wallet(id: 2, name: 'البنك', type: WalletType.bank, currency: 'EGP', status: 'active', color: 0xFF2563EB, balance: Money.parse('38930.00'), openingBalance: Money.parse('25000.00'), openingDate: DateTime(2026, 1, 1), usageCount: 22, isSavings: true),
    Wallet(id: 3, name: 'إنستاباي', type: WalletType.eWallet, currency: 'EGP', status: 'active', color: 0xFF7C3AED, balance: Money.parse('2900.00'), openingBalance: Money.zero, openingDate: DateTime(2026, 3, 1), usageCount: 18, fee: const WalletFeeRule(enabled: true, method: 'fixed', fixed: '5.00')),
  ];

  Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 400));

  @override
  Future<List<Wallet>> list() async {
    await _wait();
    return List.of(_wallets);
  }

  @override
  Future<WalletStatement> statement(int id, {required int year, required int month}) async {
    await _wait();
    final wallet = _wallets.firstWhere((w) => w.id == id, orElse: () => throw const WriteFailure(message: 'السجل غير موجود — ربما حُذف', code: 'NOT_FOUND'));
    final movements = _months.month(year, month).ledger.where((e) => e.walletId == id).toList()..sort((a, b) => a.date.compareTo(b.date) != 0 ? a.date.compareTo(b.date) : a.createdAt.compareTo(b.createdAt));
    // The demo works backwards from the invented current balance: carried forward = balance − the month's movements.
    var net = Money.zero;
    for (final m in movements) {
      net = m.kind.isInflow ? net + m.amount : net - m.amount;
    }
    var running = wallet.balance - net;
    final carried = running;
    var inflow = Money.zero;
    var outflow = Money.zero;
    final lines = <StatementLine>[];
    for (final m in movements) {
      final signed = m.kind.isInflow ? m.amount : -m.amount;
      running = running + signed;
      if (m.kind.isInflow) {
        inflow = inflow + m.amount;
      } else {
        outflow = outflow + m.amount;
      }
      lines.add(StatementLine(movement: m, counterpart: m.description, signedAmount: signed, balanceAfter: running));
    }
    return WalletStatement(wallet: wallet, carriedForward: carried, lines: lines, inflow: inflow, outflow: outflow, closingBalance: running);
  }

  Wallet _from(int id, WalletInput i, {Money? balance, int usage = 0}) => Wallet(
        id: id,
        name: i.name.trim(),
        type: i.type,
        currency: i.currency ?? 'EGP',
        status: i.status,
        color: i.color,
        balance: balance ?? Money.parse(i.openingBalance),
        openingBalance: Money.parse(i.openingBalance),
        openingDate: i.openingDate,
        notes: i.notes,
        isSavings: i.isSavings,
        usageCount: usage,
        fee: i.fee,
      );

  @override
  Future<Wallet> create(WalletInput input) async {
    await _wait();
    if (_wallets.any((w) => w.name == input.name.trim())) throw const WriteFailure(message: 'يوجد عنصر آخر بنفس الاسم', fields: {'name': 'يوجد عنصر آخر بنفس الاسم'});
    final w = _from(++_nextId, input);
    _wallets.add(w);
    return w;
  }

  @override
  Future<Wallet> update(int id, WalletInput input) async {
    await _wait();
    final i = _wallets.indexWhere((w) => w.id == id);
    final old = _wallets[i];
    // The balance moves with the opening balance (everything else stays).
    final w = _from(id, input, balance: old.balance - old.openingBalance + Money.parse(input.openingBalance), usage: old.usageCount);
    _wallets[i] = w;
    return w;
  }

  @override
  Future<void> delete(int id) async {
    await _wait();
    final i = _wallets.indexWhere((w) => w.id == id);
    if (i < 0) return;
    final w = _wallets[i];
    // A wallet with records is archived (its history stays), as the server does.
    if (w.usageCount > 0) {
      _wallets[i] = Wallet(id: w.id, name: w.name, type: w.type, currency: w.currency, status: 'archived', color: w.color, balance: w.balance, openingBalance: w.openingBalance, openingDate: w.openingDate, notes: w.notes, isSavings: w.isSavings, usageCount: w.usageCount, fee: w.fee);
    } else {
      _wallets.removeAt(i);
    }
  }
}
