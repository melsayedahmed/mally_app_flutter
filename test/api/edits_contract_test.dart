@Tags(['api'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/associations/associations_repository.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/installments/installments_repository.dart';
import 'package:mally/data/settlements/settlements_repository.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/wallets/wallets_repository.dart' show WriteFailure;

/// The web's editing actions the app now has, against the real local API
/// (development account, local database only): each write is accepted in the
/// shape the app sends, does what the web's does, and every throw-away record
/// is removed again, leaving the wallets as they were.
///   flutter test test/api/edits_contract_test.dart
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

Future<AppRepositories> signedIn() async {
  final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
  expect(await repos.auth.signIn(email: 'flutter.dev@mally.test', password: 'FlutterDev2026'), isA<SignedIn>());
  return repos;
}

DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());
  final today = day(DateTime.now());

  test('card installments: edit the plan, move a due date, swap numbers, pay chosen installments, correct the payment, filter the list, reschedule — then the purchase is deleted and the wallet is back', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final card = (await repos.cards.overview()).cards.where((c) => c.isActive && c.currency == 'EGP').firstOrNull;
    if (card == null) return markTestSkipped('no active EGP card on the development account');
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    final before = wallet.balance;
    final category = (await repos.transactions.fetchFilterOptions()).categories.first;
    final created = await repos.installments.create(
      card.id,
      PlanDraft(description: 'اختبار تقسيط', amount: '900.00', date: today, categoryId: category.id, count: 3, firstDueDate: DateTime(today.year, today.month + 2, 10)),
      requestId: ApiClient.requestId(),
    );
    final id = created.id;
    final repayments = <int>{};
    try {
      // «تعديل بيانات الخطة»
      await repos.installments.update(id, description: 'اختبار تقسيط معدّل', categoryId: category.id, notes: 'ملاحظة');
      var plan = await repos.installments.get(id);
      expect(plan.description, 'اختبار تقسيط معدّل');
      expect(plan.notes, 'ملاحظة');
      expect(plan.lines.where((l) => l.kind == 'installment').length, 3);

      // «موعد الاستحقاق»: the last installment, not billed yet, moves alone (a statement card puts it on
      // the due date of the statement that bills it, so a month later lands on a later date).
      final last = plan.lines.lastWhere((l) => l.kind == 'installment');
      expect(last.dueDateEditable, isTrue);
      final others = {for (final l in plan.lines) if (l.id != last.id) l.id: l.dueDate};
      await repos.installments.moveLineDueDate(last.id, last.dueDate.add(const Duration(days: 35)));
      plan = await repos.installments.get(id);
      expect(plan.lines.firstWhere((l) => l.id == last.id).dueDate.isAfter(last.dueDate), isTrue);
      expect({for (final l in plan.lines) if (l.id != last.id) l.id: l.dueDate}, others);

      // «رقم القسط»: 1 ↔ 2 swap.
      final first = plan.lines.firstWhere((l) => l.kind == 'installment' && l.number == 1);
      final second = plan.lines.firstWhere((l) => l.kind == 'installment' && l.number == 2);
      await repos.installments.renumberLine(first.id, 2);
      plan = await repos.installments.get(id);
      expect(plan.lines.firstWhere((l) => l.id == first.id).number, 2);
      expect(plan.lines.firstWhere((l) => l.id == second.id).number, 1);

      // «سداد أقساط»: a card repayment of the chosen installment's amount, from a wallet (the card applies it
      // oldest due first, as any card payment).
      final chosen = plan.lines.firstWhere((l) => l.id == first.id);
      await repos.installments.pay(id, fromWalletId: wallet.id, date: today, lineIds: [first.id], requestId: ApiClient.requestId());
      plan = await repos.installments.get(id);
      expect(plan.payments.where((p) => p.transferId != null && !p.reversed && p.amount == chosen.remaining), isNotEmpty);
      final afterPay = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance;
      expect(before - afterPay, chosen.remaining);
      repayments.addAll([for (final p in plan.payments) if (p.transferId != null) p.transferId!]);
      final paidLine = plan.lines.firstWhere((l) => l.id == first.id);

      // «تصحيح السداد» of the payment assigned to it (when the card assigned one).
      if (paidLine.payments.isNotEmpty) {
        final pay = paidLine.payments.first;
        await repos.installments.correctLinePayment(paidLine.id, pay.id, reason: 'اختبار التصحيح', fromWalletId: wallet.id, date: today, amount: pay.amount.formatAbs().replaceAll(',', ''), notes: 'مصحح', requestId: ApiClient.requestId());
        plan = await repos.installments.get(id);
        expect(plan.lines.firstWhere((l) => l.id == first.id).payments.first.notes, 'مصحح');
      }

      // The list's filters: this card finds it, «ملغاة» does not, 1–6 months does.
      expect((await repos.installments.overview(PlanFilters(cardId: card.id))).plans.map((p) => p.id), contains(id));
      expect((await repos.installments.overview(const PlanFilters(status: 'cancelled'))).plans.map((p) => p.id), isNot(contains(id)));
      expect((await repos.installments.overview(const PlanFilters(minCount: 1, maxCount: 6))).plans.map((p) => p.id), contains(id));
      expect((await repos.installments.overview(const PlanFilters(minCount: 25, maxCount: 120))).plans.map((p) => p.id), isNot(contains(id)));

      // «إعادة جدولة الأقساط القادمة»: the two unpaid ones become one.
      await repos.installments.reschedule(id, RescheduleDraft(count: 1, firstDueDate: DateTime(today.year, today.month + 3, 10), method: 'interest_free', reason: 'اختبار'));
      plan = await repos.installments.get(id);
      final open = [for (final l in plan.lines) if (!l.superseded && l.kind == 'installment' && !l.remaining.isZero) l];
      expect(open.length, 1);
    } finally {
      // Deleting the purchase keeps card payments on the card (as on the web): remove ours too
      // (a corrected payment was replaced by a new one, so read them again first).
      repayments.addAll([for (final p in (await repos.installments.get(id)).payments) if (p.transferId != null && !p.reversed) p.transferId!]);
      await repos.installments.delete(id, 'اختبار — حذف');
      for (final t in repayments) {
        try {
          await repos.cards.deleteRepayment(card.id, t);
        } on WriteFailure catch (e) {
          if (e.code != 'NOT_FOUND') rethrow;
        }
      }
    }
    final after = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance;
    expect(after, before);
  });

  test('a card statement opens with its figures and lists', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    for (final c in (await repos.cards.overview()).cards) {
      final card = await repos.cards.get(c.id);
      if (card.statements.isEmpty) continue;
      final s = await repos.cards.statement(card.id, card.statements.first.id);
      expect(s['id'], card.statements.first.id);
      expect(s['items'], isA<List<dynamic>>());
      expect(s['installments'], isA<List<dynamic>>());
      expect(s['credits'], isA<List<dynamic>>());
      expect(Money.parse('${s['balance']}'), card.statements.first.total);
      return;
    }
    markTestSkipped('no card with a statement on the development account');
  });

  test('a debt payment is corrected: the remaining and the wallet follow; the debt is removed after', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    final before = wallet.balance;
    final debt = await repos.settlements.create(SettlementKind.debt, SettlementDraft(date: today, personName: 'اختبار تعديل دفعة', principal: '500.00', affectsWallet: false), requestId: ApiClient.requestId());
    try {
      var s = await repos.settlements.addRepayment(SettlementKind.debt, debt.id, RepaymentDraft(date: today, amount: '100.00', walletId: wallet.id, notes: ''), requestId: ApiClient.requestId());
      expect(s.remaining, Money.parse('400.00'));
      final r = s.repayments.single;
      s = await repos.settlements.updateRepayment(SettlementKind.debt, debt.id, r.id, RepaymentDraft(date: today, amount: '150.00', walletId: wallet.id, notes: 'معدلة'));
      expect(s.remaining, Money.parse('350.00'));
      expect(s.repayments.single.amount, Money.parse('150.00'));
      expect(s.repayments.single.notes, 'معدلة');
      final mid = (await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance;
      expect(before - mid, Money.parse('150.00'));
    } finally {
      await repos.settlements.delete(SettlementKind.debt, debt.id);
    }
    expect((await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance, before);
  });

  test('a certificate is edited (bank, number) and a zakat payment is edited (amount, notes); both removed after', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final certId = await repos.wealth.createCertificate({
      'certificateNumber': 'TEST-EDIT-1',
      'bankName': 'بنك الاختبار',
      'principal': '1000.00',
      'annualRatePercent': '20',
      'durationYears': 3,
      'maturityDate': isoDay(DateTime(today.year + 3, today.month, today.day)),
      'payoutFrequency': 'monthly',
    });
    try {
      await repos.wealth.updateCertificate(certId, {'bankName': 'بنك معدّل', 'certificateNumber': 'TEST-EDIT-2'});
      final c = await repos.wealth.certificate(certId);
      expect(c.bankName, 'بنك معدّل');
      expect(c.number, 'TEST-EDIT-2');
      expect(c.principal, Money.parse('1000.00'));
    } finally {
      await repos.wealth.deleteCertificate(certId);
    }

    await repos.wealth.addZakatPayment({'date': isoDay(today), 'amount': '50.00', 'notes': 'اختبار تعديل'});
    final added = (await repos.wealth.zakat()).payments.firstWhere((p) => p.notes == 'اختبار تعديل');
    try {
      await repos.wealth.updateZakatPayment(added.id, {'date': isoDay(today), 'amount': '75.00', 'notes': 'اختبار تعديل 2'});
      final edited = (await repos.wealth.zakat()).payments.firstWhere((p) => p.id == added.id);
      expect(edited.amount, Money.parse('75.00'));
      expect(edited.notes, 'اختبار تعديل 2');
    } finally {
      await repos.wealth.deleteZakatPayment(added.id);
    }
  });

  test('an association payment is edited (date, notes) without changing its amount; the association removed after', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    final before = wallet.balance;
    final a = await repos.associations.create(AssociationDraft(name: 'جمعية اختبار التعديل', frequency: 'monthly', shares: '1', shareAmount: '100.00', installmentsCount: 3, startDate: today.subtract(const Duration(days: 10)), collectionTurns: const [3], defaultWalletId: wallet.id));
    try {
      final paid = await repos.associations.pay(a.id, date: today, walletId: wallet.id, applyFee: false, requestId: ApiClient.requestId());
      final pay = paid.payments.single;
      final earlier = today.subtract(const Duration(days: 1));
      await repos.associations.updatePayment(a.id, pay.id, date: earlier, walletId: wallet.id, applyFee: false, notes: 'معدلة');
      final after = (await repos.associations.get(a.id)).payments.single;
      expect(after.date, earlier);
      expect(after.notes, 'معدلة');
      expect(after.amount, pay.amount);
    } finally {
      await repos.associations.delete(a.id);
    }
    expect((await repos.wallets.list()).firstWhere((w) => w.id == wallet.id).balance, before);
  });

  test('subcategories: added to a category, chosen on an expense (listed and filtered), renamed, deleted — the expense stays in its category', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final extras = repos.parity.extras;
    final cats = await extras.master('categories');
    final cat = cats.firstWhere((c) => c['status'] == 'active');
    final catId = cat['id'] as int;
    final wallet = [for (final w in await repos.wallets.list()) if (w.isActive && !w.isCreditCard && w.currency == 'EGP') w].first;
    var category = await extras.addSubcategory(catId, name: 'اختبار فرعي', monthlyBudget: '150');
    final sub = category.list('subcategories').firstWhere((s) => s['name'] == 'اختبار فرعي');
    final subId = sub['id'] as int;
    expect(sub['monthlyBudget'], '150.00');
    // The form's options carry it under its category.
    final options = await repos.transactions.fetchFilterOptions();
    expect(options.categories.firstWhere((c) => c.id == catId).subcategories.map((s) => s.id), contains(subId));
    final record = await repos.writes.createTx(
      TxDraft(kind: TxKind.expense, date: today, amount: '12.00', walletId: wallet.id, refId: catId, subcategoryId: subId, description: 'اختبار فرعي'),
      requestId: ApiClient.requestId(),
    );
    try {
      expect(record.subcategoryId, subId);
      expect(record.refLabel, '${record.refName} · اختبار فرعي');
      final page = await repos.transactions.fetchPage(TxQuery(kind: TxKind.expense, year: today.year, month: today.month, refId: catId, subcategoryId: subId));
      expect(page.items.map((r) => r.id), [record.id]);
      category = await extras.saveSubcategory(subId, name: 'اختبار فرعي 2', monthlyBudget: null);
      expect(category.list('subcategories').firstWhere((s) => s['id'] == subId)['monthlyBudget'], isNull);
      expect((await repos.transactions.fetchRecord(TxKind.expense, record.id)).subcategoryName, 'اختبار فرعي 2');
      // Edit: no subcategory any more.
      final edited = await repos.writes.updateTx(record.id, TxDraft(kind: TxKind.expense, date: today, amount: '12.00', walletId: wallet.id, refId: catId, description: 'اختبار فرعي'));
      expect(edited.subcategoryId, isNull);
      await repos.writes.updateTx(record.id, TxDraft(kind: TxKind.expense, date: today, amount: '12.00', walletId: wallet.id, refId: catId, subcategoryId: subId, description: 'اختبار فرعي'));
      category = await extras.deleteSubcategory(subId);
      expect(category.list('subcategories').any((s) => s['id'] == subId), isFalse);
      final kept = await repos.transactions.fetchRecord(TxKind.expense, record.id);
      expect(kept.refId, catId);
      expect(kept.subcategoryId, isNull);
    } finally {
      await repos.writes.deleteTx(TxKind.expense, record.id);
    }
  });
}
