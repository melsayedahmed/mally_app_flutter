@Tags(['api'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/transactions/refunds.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/wallets/consolidations.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

import 'api_contract_test.dart' show apiReachable, signedIn;

/// P1 end to end against the real local API (P1·S12): payment instruments on records, refunds of an expense, and
/// merging a wallet into an account with each way of closing its balance (a transfer, an adjustment, both) —
/// preview, a stale preview refused, a repeated confirmation recorded once, two confirmations at once, undo.
/// Every movement the server sends is read as a kind the app knows. Development account, local database only.
/// Out of the way: this test's own records on the wallet removed (refunds, then expenses, income and transfers, then
/// its payment instruments), then the wallet itself; archived if anything still holds it.
Future<void> retire(AppRepositories repos, int id) async {
  final now = DateTime.now();
  final mine = (await repos.transactions.fetchLedger(year: now.year, month: now.month)).where((m) => m.walletId == id).toList();
  for (final m in mine.where((m) => m.kind == MovementKind.expenseRefund)) {
    await repos.refunds.remove(m.sourceId);
  }
  for (final m in mine) {
    switch (m.kind) {
      case MovementKind.expense:
        await repos.writes.deleteTx(TxKind.expense, m.sourceId).catchError((_) {});
      case MovementKind.income:
        await repos.writes.deleteTx(TxKind.income, m.sourceId).catchError((_) {});
      case MovementKind.transferIn || MovementKind.transferOut:
        await repos.writes.deleteTransfer(m.sourceId).catchError((_) {});
      default:
        break;
    }
  }
  for (final i in (await repos.instruments.list()).where((i) => i.walletId == id)) {
    await repos.instruments.remove(i.id).then<void>((_) {}, onError: (_) {});
  }
  try {
    await repos.wallets.delete(id);
  } on Object {
    await repos.api!.patch('/wallets/$id', {'status': 'archived'});
  }
}

void main() {
  late bool up;
  setUpAll(() async {
    up = await apiReachable();
    if (!up) return;
    // Wallets an interrupted run of this test left behind (named «P1 …»): removed, or archived when they have records.
    final repos = await signedIn();
    for (final w in await repos.wallets.list()) {
      if (w.isActive && w.name.startsWith('P1 ')) await retire(repos, w.id);
    }
  });

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final monthStart = DateTime(now.year, now.month);
  final tag = now.microsecondsSinceEpoch % 1000000;

  /// A wallet of this test only, archived at the end (its records stay): the free plan allows one more wallet here.
  Future<Wallet> wallet(AppRepositories repos, String name, String opening) async {
    final w = await repos.wallets.create(WalletInput(name: '$name $tag', type: WalletType.bank, openingBalance: opening, openingDate: monthStart, color: 0xFF2563EB));
    addTearDown(() => retire(repos, w.id));
    return w;
  }
  Future<Money> balanceOf(AppRepositories repos, int id) async => (await repos.wallets.list()).firstWhere((w) => w.id == id).balance;
  Future<List<LedgerMovement>> ledger(AppRepositories repos) => repos.transactions.fetchLedger(year: now.year, month: now.month);

  test('a payment instrument: created, renamed, named on an expense; the wallet alone holds the balance', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final bank = await wallet(repos, 'P1 بنك', '1000.00');
    final created = await repos.instruments.create(InstrumentInput(walletId: bank.id, kind: InstrumentKind.instapay, name: 'إنستاباي $tag'));
    final renamed = await repos.instruments.update(created.id, InstrumentInput(walletId: bank.id, kind: InstrumentKind.instapay, name: 'إنستاباي البنك $tag'));
    expect(renamed.name, 'إنستاباي البنك $tag');
    expect((await repos.instruments.list()).map((i) => i.id), contains(created.id));
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final e = await repos.writes.createTx(TxDraft(kind: TxKind.expense, date: today, amount: '40.00', walletId: bank.id, refId: category.id, instrumentId: created.id), requestId: ApiClient.requestId());
    expect(e.instrumentName, 'إنستاباي البنك $tag');
    expect(await balanceOf(repos, bank.id), Money.parse('960'));
  });

  test('refunds: partial and several, never more than is left nor before the expense; a repeat once; removed restores', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final bank = await wallet(repos, 'P1 استرداد', '1000.00');
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final e = await repos.writes.createTx(TxDraft(kind: TxKind.expense, date: today, amount: '200.00', walletId: bank.id, refId: category.id), requestId: ApiClient.requestId());
    final before = await repos.refunds.list(e.id);
    expect((before.remaining, before.canRefund), (Money.parse('200'), true));

    final rid = ApiClient.requestId();
    final first = await repos.refunds.create(e.id, RefundInput(walletId: bank.id, date: today, amount: '50.00'), requestId: rid);
    expect((await repos.refunds.create(e.id, RefundInput(walletId: bank.id, date: today, amount: '50.00'), requestId: rid)).id, first.id);
    await repos.refunds.create(e.id, RefundInput(walletId: bank.id, date: today, amount: '30.00'), requestId: ApiClient.requestId());
    await expectLater(repos.refunds.create(e.id, RefundInput(walletId: bank.id, date: today, amount: '120.01'), requestId: ApiClient.requestId()), throwsA(isA<WriteFailure>()));
    await expectLater(repos.refunds.create(e.id, RefundInput(walletId: bank.id, date: today.subtract(const Duration(days: 1)), amount: '1.00'), requestId: ApiClient.requestId()), throwsA(isA<WriteFailure>()));
    final after = await repos.refunds.list(e.id);
    expect((after.refunded, after.remaining, after.refunds.length), (Money.parse('80'), Money.parse('120'), 2));
    expect(await balanceOf(repos, bank.id), Money.parse('880'));
    // The month's movements read the refund as its own kind: money given back, never income.
    final mine = (await ledger(repos)).where((m) => m.walletId == bank.id).toList();
    expect(mine.where((m) => m.kind == MovementKind.expenseRefund).length, 2);
    expect(mine.any((m) => m.kind == MovementKind.unknown || m.kind == MovementKind.income), isFalse);
    for (final r in after.refunds) {
      await repos.refunds.remove(r.id);
    }
    expect(await balanceOf(repos, bank.id), Money.parse('800'));
    await repos.writes.deleteTx(TxKind.expense, e.id);
    expect(await balanceOf(repos, bank.id), Money.parse('1000'));
  });

  test('a merge, each way of closing the balance: preview, stale refused, a repeat once, two at once one wins, undo', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    // Into one of the account's own wallets: its balance is checked against where it started.
    final bank = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard && w.currency == 'EGP' && !w.name.startsWith('P1 '));
    final start = bank.balance;
    // Opened at zero and given 300 by an income, so that at the end it empties and is archived.
    final card = await wallet(repos, 'P1 كارت', '0.00');
    final source = (await repos.transactions.fetchFilterOptions()).incomeSources.first;
    await repos.writes.createTx(TxDraft(kind: TxKind.income, date: today, amount: '300.00', walletId: card.id, refId: source.id), requestId: ApiClient.requestId());
    ConsolidationRequest req(String transfer, String adjustment) =>
        ConsolidationRequest(sourceWalletId: card.id, targetWalletId: bank.id, date: today, transferAmount: transfer, adjustmentAmount: adjustment, instrumentKind: 'debit_card', instrumentName: 'كارت $tag');

    for (final (transfer, adjustment) in [('300.00', '0'), ('0', '300.00'), ('100.00', '200.00')]) {
      final r = req(transfer, adjustment);
      final p = await repos.consolidations.preview(r);
      expect(p.blockers, isEmpty);
      expect((p.sourceBalance, p.transferAmount, p.adjustmentAmount), (Money.parse('300'), Money.parse(transfer), Money.parse(adjustment)));
      expect(p.netWorthChange, -Money.parse(adjustment));
      // A preview that no longer matches is refused, nothing written.
      await expectLater(repos.consolidations.confirm(req('0', '0'), previewHash: p.previewHash, requestId: ApiClient.requestId()), throwsA(isA<WriteFailure>()));
      final rid = ApiClient.requestId();
      // Two different confirmations at once: one merge.
      final both = await Future.wait([
        repos.consolidations.confirm(r, previewHash: p.previewHash, requestId: rid).then<Object>((m) => m, onError: (Object e) => e),
        repos.consolidations.confirm(r, previewHash: p.previewHash, requestId: ApiClient.requestId()).then<Object>((m) => m, onError: (Object e) => e),
      ]);
      final merged = both.whereType<WalletConsolidation>().toList();
      expect(merged, hasLength(1), reason: '$both');
      expect(both.whereType<WriteFailure>(), hasLength(1));
      final m = merged.single;
      // The same request again returns the same merge.
      expect((await repos.consolidations.confirm(r, previewHash: p.previewHash, requestId: rid).then<Object>((x) => x, onError: (Object e) => e)), anyOf(isA<WriteFailure>(), predicate<Object>((x) => x is WalletConsolidation && x.id == m.id)));
      expect(await balanceOf(repos, bank.id), start + Money.parse(transfer));
      final movements = (await ledger(repos)).where((x) => x.walletId == card.id || x.walletId == bank.id).toList();
      expect(movements.any((x) => x.kind == MovementKind.unknown), isFalse);
      if (adjustment != '0') expect(movements.where((x) => x.kind == MovementKind.consolidationAdjustmentOut && x.walletId == card.id), hasLength(1));
      expect((await repos.consolidations.list()).map((c) => c.id), contains(m.id));
      final undone = await repos.consolidations.undo(m.id);
      expect(undone.consolidation.undone, isTrue);
      expect((await balanceOf(repos, bank.id), await balanceOf(repos, card.id)), (start, Money.parse('300')));
    }
  });
}
