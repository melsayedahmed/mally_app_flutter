@Tags(['api'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/associations/associations_repository.dart';
import 'package:mally/data/cards/cards_repository.dart';
import 'package:mally/data/recurring/recurring_repository.dart';
import 'package:mally/data/installments/installments_repository.dart';
import 'package:mally/data/settlements/settlements_repository.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

/// The repositories against the real local API (`npm run dev`, port 4000), with
/// a development account that exists only in the local database. Checks that
/// every response is read as the server sends it. Skipped when no local API runs.
///   flutter test test/api            (MALLY_TEST_API=http://127.0.0.1:4000 by default)
const testEmail = 'flutter.dev@mally.test';
const testPassword = 'FlutterDev2026';

final apiBase = Uri.parse(Platform.environment['MALLY_TEST_API'] ?? 'http://127.0.0.1:4000');

Future<bool> apiReachable() async {
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final res = await (await client.getUrl(apiBase.replace(path: '/api/health'))).close();
    client.close(force: true);
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

/// Signed-in repositories for the development account.
Future<AppRepositories> signedIn() async {
  final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
  final result = await repos.auth.signIn(email: testEmail, password: testPassword);
  expect(result, isA<SignedIn>());
  return repos;
}

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());

  test('sign-in: a wrong password is refused with the server\'s message; the session survives a restore', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
    await expectLater(repos.auth.signIn(email: testEmail, password: 'wrong-password-1'), throwsA(isA<AuthFailure>().having((f) => f.message, 'message', isNotNull)));
    expect(await repos.auth.restore(), isNull);
    final result = await repos.auth.signIn(email: testEmail, password: testPassword);
    final session = (result as SignedIn).session;
    expect(session.email, testEmail);
    final restored = await repos.auth.restore();
    expect(restored?.email, testEmail);
    await repos.auth.signOut();
    expect(await repos.auth.restore(), isNull);
  });

  test('a call without a session reports the session expired', () async {
    if (!up) return markTestSkipped('no local API');
    final api = ApiClient(baseUrl: apiBase, cookies: CookieStore(MemoryCookiePersistence()));
    await expectLater(api.get('/wallets'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(api.sessionExpired.value, 1);
  });

  test('validation errors come back per field', () async {
    if (!up) return markTestSkipped('no local API');
    final api = ApiClient(baseUrl: apiBase, cookies: CookieStore(MemoryCookiePersistence()));
    await expectLater(
      api.post('/auth/register', {'email': 'not-an-email', 'phone': '1', 'password': 'x', 'confirmPassword': 'y'}),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 400).having((e) => e.fields.keys, 'fields', containsAll(['email', 'phone', 'password']))),
    );
  });

  test('dashboard, transactions, ledger and filters read the server\'s answers', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final now = DateTime.now();
    final data = await repos.dashboard.fetchOverview(year: now.year, month: now.month);
    expect(data.isDemo, isFalse);
    expect(data.walletCount, greaterThan(0));
    expect(data.net, data.monthlyIncome - data.monthlyExpenses);

    final options = await repos.transactions.fetchFilterOptions();
    expect(options.wallets, isNotEmpty);
    expect(options.categories, isNotEmpty);
    final page = await repos.transactions.fetchPage(TxQuery(kind: TxKind.expense, year: now.year, month: now.month));
    expect(page.page, 1);
    final totals = await repos.transactions.fetchMonthTotals(year: now.year, month: now.month);
    expect(totals.totalExpenses, data.monthlyExpenses);
    await repos.transactions.fetchLedger(year: now.year, month: now.month);
  });

  test('notifications: list, preferences', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final page = await repos.notifications.list();
    expect(page.unreadCount, greaterThanOrEqualTo(0));
    final prefs = await repos.notifications.preferences();
    expect(prefs.values.keys, containsAll(['inAppFinancial', 'emailSecurity']));
  });

  test('an expense: saved once per requestId, edited with tags, deleted; balances follow', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallets = await repos.wallets.list();
    final wallet = wallets.firstWhere((w) => w.isActive && !w.isCreditCard);
    final options = await repos.transactions.fetchFilterOptions();
    final category = options.categories.first;
    final today = DateTime.now();
    final draft = TxDraft(kind: TxKind.expense, date: DateTime(today.year, today.month, today.day), amount: '12.34', walletId: wallet.id, refId: category.id, description: 'اختبار عقد API');
    final requestId = ApiClient.requestId();
    final first = await repos.writes.createTx(draft, requestId: requestId);
    final again = await repos.writes.createTx(draft, requestId: requestId); // a retried save
    expect(again.id, first.id, reason: 'the same requestId must never record twice');
    expect(first.amount.toString(), '12.34');
    final after = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id);
    expect(after.balance, wallet.balance - first.amount);

    final tag = await repos.writes.createTag('اختبار ${today.microsecondsSinceEpoch % 100000}', TagColor.blue);
    final edited = await repos.writes.updateTx(first.id, TxDraft(kind: TxKind.expense, date: draft.date, amount: '20.00', walletId: wallet.id, refId: category.id, description: 'معدّل', tagIds: [tag.id]));
    expect(edited.amount.toString(), '20');
    expect(edited.description, 'معدّل');
    expect(edited.tags.map((t) => t.id), [tag.id]);

    await repos.writes.deleteTx(TxKind.expense, first.id);
    await expectLater(repos.transactions.fetchRecord(TxKind.expense, first.id), throwsA(isA<Object>()));
    final restored = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id);
    expect(restored.balance, wallet.balance);
  });

  test('validation: a refused expense comes back per field', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).first;
    await expectLater(
      repos.writes.createTx(TxDraft(kind: TxKind.expense, date: DateTime.now(), amount: '0', walletId: wallet.id, refId: 999999999), requestId: ApiClient.requestId()),
      throwsA(isA<WriteFailure>()),
    );
  });

  test('a transfer: both wallets move, then back on delete; the same wallet twice is refused', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallets = (await repos.wallets.list()).where((w) => w.isActive && !w.isCreditCard && w.currency == 'EGP').toList();
    final from = wallets[0];
    final to = wallets[1];
    final t = await repos.writes.createTransfer(TransferDraft(date: DateTime.now(), amount: '5.00', fromWalletId: from.id, toWalletId: to.id, notes: 'اختبار'), requestId: ApiClient.requestId());
    expect(t.fromWalletName, from.name);
    final read = await repos.writes.getTransfer(t.id);
    expect(read.amount.toString(), '5');
    final now = await repos.wallets.list();
    expect(now.firstWhere((w) => w.id == to.id).balance, to.balance + read.amount);
    await repos.writes.deleteTransfer(t.id);
    expect((await repos.wallets.list()).firstWhere((w) => w.id == from.id).balance, from.balance);
    await expectLater(repos.writes.createTransfer(TransferDraft(date: DateTime.now(), amount: '5.00', fromWalletId: from.id, toWalletId: from.id), requestId: ApiClient.requestId()), throwsA(isA<WriteFailure>()));
  });

  test('a wallet statement: carried forward + the month = closing balance', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).first;
    final now = DateTime.now();
    final s = await repos.wallets.statement(wallet.id, year: now.year, month: now.month);
    expect(s.carriedForward + s.inflow - s.outflow, s.closingBalance);
    if (s.lines.isNotEmpty) expect(s.lines.last.balanceAfter, s.closingBalance);
  });

  test('a loan: one per requestId; a repayment lowers what is left and refills the wallet; deleted cleanly', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard);
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final draft = SettlementDraft(date: day, personName: 'اختبار سلفة', principal: '300.00', walletId: wallet.id);
    final rid = ApiClient.requestId();
    final loan = await repos.settlements.create(SettlementKind.loan, draft, requestId: rid);
    final again = await repos.settlements.create(SettlementKind.loan, draft, requestId: rid);
    expect(again.id, loan.id, reason: 'the same requestId must never record twice');
    expect(loan.remaining.toString(), '300');
    final afterLoan = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id);
    expect(afterLoan.balance, wallet.balance - loan.principal);

    final repaid = await repos.settlements.addRepayment(SettlementKind.loan, loan.id, RepaymentDraft(date: day, amount: '120.00', walletId: wallet.id), requestId: ApiClient.requestId());
    expect(repaid.remaining.toString(), '180');
    expect(repaid.repayments, hasLength(1));
    await expectLater(
      repos.settlements.addRepayment(SettlementKind.loan, loan.id, RepaymentDraft(date: day, amount: '999.00', walletId: wallet.id), requestId: ApiClient.requestId()),
      throwsA(isA<WriteFailure>()),
      reason: 'more than what is left is refused by the server',
    );
    final back = await repos.settlements.deleteRepayment(SettlementKind.loan, loan.id, repaid.repayments.single.id);
    expect(back.remaining.toString(), '300');
    await repos.settlements.delete(SettlementKind.loan, loan.id);
    expect((await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance, wallet.balance);
  });

  test('an installment loan: the schedule from the server, the first installment paid, then removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard);
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final terms = LoanTermsDraft(firstDueDate: DateTime(day.year, day.month + 1, day.day), count: 4, interestMethod: 'flat_rate', rate: '10');
    final preview = await repos.settlements.previewSchedule(principal: '4000.00', date: day, terms: terms);
    expect(preview.lines, hasLength(4));
    final debt = await repos.settlements.create(
      SettlementKind.debt,
      SettlementDraft(date: day, personName: 'اختبار قرض', principal: '4000.00', walletId: wallet.id, debtType: DebtType.installment, terms: terms, repaymentWalletId: wallet.id),
      requestId: ApiClient.requestId(),
    );
    expect(debt.debtType, DebtType.installment);
    expect(debt.installments, hasLength(4));
    expect(debt.loan!.contractTotal, preview.total);
    final first = debt.installments.first;
    final paid = await repos.settlements.addRepayment(SettlementKind.debt, debt.id, RepaymentDraft(date: day, amount: first.amount.formatAbs().replaceAll(',', ''), walletId: wallet.id, installmentId: first.id), requestId: ApiClient.requestId());
    expect(paid.installments.first.status, 'paid');
    expect(paid.loan!.paidCount, 1);
    await repos.settlements.delete(SettlementKind.debt, debt.id);
  });

  test('a credit card: a purchase raises what is owed (once per requestId), a payment lowers it; reversed and deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final overview = await repos.cards.overview();
    expect(overview.cards, isNotEmpty, reason: 'the development account has a card');
    final card = overview.cards.first;
    final before = card.figures.outstanding;
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final rid = ApiClient.requestId();
    await repos.cards.addPurchase(card.id, date: day, amount: '40.00', categoryId: category.id, description: 'اختبار شراء', requestId: rid);
    await repos.cards.addPurchase(card.id, date: day, amount: '40.00', categoryId: category.id, description: 'اختبار شراء', requestId: rid);
    var detail = await repos.cards.get(card.id);
    expect(detail.figures.outstanding, before + Money.parse('40.00'), reason: 'one purchase, however many retries');
    final purchase = detail.charges.firstWhere((c) => c.description == 'اختبار شراء');

    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard && w.currency == card.currency);
    await repos.cards.addRepayment(card.id, fromWalletId: wallet.id, date: day, amount: '15.00', requestId: ApiClient.requestId());
    detail = await repos.cards.get(card.id);
    expect(detail.figures.outstanding, before + Money.parse('25.00'));
    final payment = detail.credits.firstWhere((c) => c.isRepayment && c.amount == Money.parse('15.00'));
    await repos.cards.reverseRepayment(card.id, payment.sourceId);
    detail = await repos.cards.get(card.id);
    expect(detail.figures.outstanding, before + Money.parse('40.00'));

    await repos.cards.deletePurchase(card.id, purchase.sourceId);
    detail = await repos.cards.get(card.id);
    expect(detail.figures.outstanding, before);

    // Settings round-trip: what the phone form doesn't show stays as stored.
    final updated = await repos.cards.update(card.id, CardDraft(name: card.name, creditLimit: card.creditLimit.formatAbs().replaceAll(',', ''), repaymentMode: card.repaymentMode, issuer: card.issuer ?? '', lastFour: card.lastFour ?? '', statementClosingDay: card.statementClosingDay, dueRule: card.dueRule ?? 'days_after_close', paymentDueDays: card.paymentDueDays, paymentDueDay: card.paymentDueDay, repaymentDays: card.repaymentDays), keep: card.raw);
    expect(updated.raw['reminderDays'], card.raw['reminderDays']);
  });

  test('an installment plan: previewed, created, an installment paid and unpaid, quoted, deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final card = (await repos.cards.overview()).cards.first;
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final draft = PlanDraft(description: 'اختبار تقسيط', amount: '600.00', date: day, categoryId: category.id, count: 3, firstDueDate: DateTime(day.year, day.month + 1, day.day));
    final preview = await repos.installments.preview(card.id, draft);
    expect(preview.lines, hasLength(3));
    expect(preview.totalPayable, Money.parse('600.00'));
    final rid = ApiClient.requestId();
    final plan = await repos.installments.create(card.id, draft, requestId: rid);
    expect(plan.lines.where((l) => l.kind == 'installment'), hasLength(3));

    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard && w.currency == card.currency);
    final first = plan.lines.firstWhere((l) => l.kind == 'installment');
    await repos.installments.payLine(first.id, date: day, fromWalletId: wallet.id, requestId: ApiClient.requestId());
    var detail = await repos.installments.get(plan.id);
    expect(detail.lines.firstWhere((l) => l.id == first.id).status, 'paid');
    expect(detail.installmentsPaid, 1);
    await repos.installments.unpayLine(first.id, 'اختبار');
    detail = await repos.installments.get(plan.id);
    expect(detail.installmentsPaid, 0);

    final quote = await repos.installments.settlementQuote(plan.id, day);
    expect(quote.total, Money.parse('600.00'));
    final del = await repos.installments.deletePreview(plan.id);
    expect(del['canDelete'], isTrue);
    await repos.installments.delete(plan.id, 'اختبار');
  });

  test('an association with a half share: two turns (whole + half), an installment paid once per requestId, reversed, deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard);
    final today = DateTime.now();
    final draft = AssociationDraft(name: 'اختبار جمعية', frequency: 'monthly', shares: '1.5', shareAmount: '100.00', installmentsCount: 4, startDate: DateTime(today.year, today.month, 1), collectionTurns: [2, 4], defaultWalletId: wallet.id);
    expect(turnsFor(draft.shares), 2);
    final created = await repos.associations.create(draft);
    final a = await repos.associations.get(created.id);
    expect(a.installmentAmount, Money.parse('150.00'), reason: '1.5 shares × 100');
    expect(a.turns, hasLength(2));
    expect(a.turns.last.isHalf, isTrue);
    expect(a.turns.first.amount, a.turns.last.amount + a.turns.last.amount, reason: 'a half turn collects half the pot');

    final rid = ApiClient.requestId();
    final day = DateTime(today.year, today.month, today.day);
    await repos.associations.pay(a.id, date: day, walletId: wallet.id, applyFee: false, requestId: rid);
    final again = await repos.associations.pay(a.id, date: day, walletId: wallet.id, applyFee: false, requestId: rid);
    expect(again.payments.where((p) => !p.reversed), hasLength(1), reason: 'one payment, however many retries');
    await repos.associations.reversePayment(a.id, again.payments.first.id, reason: 'اختبار');
    final after = await repos.associations.get(a.id);
    expect(after.payments.first.reversed, isTrue);
    await repos.associations.delete(a.id);
  });

  test('a recurring expense: month-end dates never drift; edit, pause, resume, skip the next, end, delete', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = (await repos.wallets.list()).firstWhere((w) => w.isActive && !w.isCreditCard);
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final start = DateTime(DateTime.now().year + 1, 1, 31);
    final created = await repos.recurring.create(RecurringDraft(kind: 'expense', name: 'اختبار تكرار', amount: '99.00', walletId: wallet.id, refId: category.id, frequency: 'monthly', startDate: start, autoCreate: false));
    final r = await repos.recurring.get(created.id);
    expect(r.upcoming.take(3).map((d) => '${d.month}-${d.day}'), ['1-31', '2-${DateTime(start.year, 3, 0).day}', '3-31']);
    final edited = await repos.recurring.update(r.id, RecurringDraft(kind: 'expense', name: 'اختبار تكرار ٢', amount: '120.00', walletId: wallet.id, refId: category.id, frequency: 'monthly', interval: 2, startDate: start, autoCreate: false));
    expect(edited.interval, 2);
    expect(edited.amount, Money.parse('120.00'));
    await repos.recurring.setStatus(r.id, 'pause');
    expect((await repos.recurring.get(r.id)).status, 'paused');
    await repos.recurring.setStatus(r.id, 'resume');
    final before = (await repos.recurring.get(r.id)).nextDate;
    await repos.recurring.skipNext(r.id);
    expect((await repos.recurring.get(r.id)).nextDate, isNot(before));
    await repos.recurring.setStatus(r.id, 'end');
    expect((await repos.recurring.get(r.id)).status, 'ended');
    await repos.recurring.delete(r.id);
  });
}
