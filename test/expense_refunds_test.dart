import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/refunds.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/transactions/widgets/refunds_section.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Refunds of an expense on the phone (P1·S11), as the server (S10) and the web: a refund is money given back,
/// never income — the movement adds to its wallet and is spending given back; never more than what is left of the
/// expense nor before it; only into an active wallet of the expense's currency, never a credit card; the expense's
/// details show what came back and what is left, and an expense that can't take one says why. Illustrative data.
void main() {
  Wallet wallet(int id, String name, {String status = 'active', bool isCreditCard = false, String currency = 'EGP'}) => Wallet(
        id: id,
        name: name,
        type: WalletType.bank,
        currency: currency,
        status: status,
        color: 0xFF2563EB,
        balance: Money.parse('1000'),
        openingBalance: Money.zero,
        openingDate: DateTime(2026),
        isCreditCard: isCreditCard,
      );
  final listJson = <String, dynamic>{
    'expenseId': 7,
    'expenseAmount': '1000.00',
    'refunded': '400.00',
    'remaining': '600.00',
    'notRefundable': null,
    'refunds': [
      {'id': 1, 'expenseId': 7, 'walletId': 2, 'walletName': 'خزنة البيت', 'currency': 'EGP', 'date': '2026-04-05', 'amount': '400.00', 'instrumentId': null, 'instrumentName': null, 'notes': null, 'createdAt': '2026-04-05T10:00:00Z'},
    ],
  };

  group('rules', () {
    test('a refund adds to its wallet and is spending given back, never income', () {
      final k = MovementKind.fromApi('expense_refund');
      expect((k.effect, k.movementClass, k.label), (1, MovementClass.expense, 'استرداد مصروف'));
    });

    test('never more than what is left, never before the expense; into an active wallet of its currency, never a card', () {
      final day = DateTime(2026, 3, 10);
      expect(refundProblem(remaining: Money.parse('600'), expenseDate: day, amount: Money.parse('600'), date: day), isNull);
      expect(refundProblem(remaining: Money.parse('600'), expenseDate: day, amount: Money.parse('600.01'), date: day), 'مجموع الاستردادات لا يتجاوز مبلغ المصروف');
      expect(refundProblem(remaining: Money.parse('600'), expenseDate: day, amount: Money.parse('1'), date: DateTime(2026, 3, 9)), 'تاريخ الاسترداد لا يكون قبل تاريخ المصروف');
      final wallets = [wallet(1, 'بنك'), wallet(2, 'فيزا', isCreditCard: true), wallet(3, 'دولار', currency: 'USD'), wallet(4, 'قديمة', status: 'archived')];
      expect(refundWallets(wallets, 'EGP').map((w) => w.id), [1]);
    });

    test('the server’s shapes', () {
      final data = ExpenseRefunds.fromJson(listJson);
      expect((data.expenseAmount, data.refunded, data.remaining, data.canRefund), (Money.parse('1000'), Money.parse('400'), Money.parse('600'), true));
      expect(data.refunds.single.walletName, 'خزنة البيت');
      expect(ExpenseRefunds.fromJson({...listJson, 'remaining': '0.00'}).canRefund, isFalse);
      expect(ExpenseRefunds.fromJson({...listJson, 'notRefundable': 'سبب'}).canRefund, isFalse);
      expect(RefundInput(walletId: 2, date: DateTime(2026, 4, 5), amount: ' 400 ', notes: '').toJson(requestId: 'r1'), {'walletId': 2, 'date': '2026-04-05', 'amount': '400', 'requestId': 'r1'});
    });
  });

  group('screens', () {
    Future<void> host(WidgetTester tester, Widget child, {AppRepositories? repos, Locale locale = const Locale('ar')}) async {
      tester.view.physicalSize = const Size(390 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(SettingsScope(
        settings: AppSettings(),
        child: Repos(
          repositories: repos ?? demoRepos(transactionsLatency: Duration.zero),
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Widget card(Json json) => RefundsCard(data: ExpenseRefunds.fromJson(json), currency: 'EGP', onAdd: () {}, onRemove: (_) {});

    testWidgets('what came back and what is left; a new refund offered only while something is left; a card purchase says why not', (tester) async {
      await host(tester, card(listJson));
      expect(find.text('الاستردادات'), findsOneWidget);
      expect(find.text('تسجيل استرداد'), findsOneWidget);
      expect(find.textContaining('خزنة البيت'), findsOneWidget);
      await host(tester, card({...listJson, 'remaining': '0.00'}));
      expect(find.text('تسجيل استرداد'), findsNothing);
      await host(tester, card({...listJson, 'refunds': <Json>[], 'notRefundable': 'مشتريات البطاقة الائتمانية تُصحَّح من صفحة البطاقة (رصيد دائن على الكشف)، وليس باسترداد'}));
      expect(find.textContaining('صفحة البطاقة'), findsOneWidget);
      expect(find.text('تسجيل استرداد'), findsNothing);
    });

    testWidgets('English', (tester) async {
      await tester.runAsync(() => loadServerEnglish(rootBundle));
      await host(tester, card({...listJson, 'refunds': <Json>[]}), locale: const Locale('en'));
      expect(find.text('Refunds'), findsOneWidget);
      expect(find.text('Record a refund'), findsOneWidget);
      expect(find.textContaining('never counted as income'), findsOneWidget);
    });
  });
}
