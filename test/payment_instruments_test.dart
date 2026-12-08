import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/demo_transactions.dart' show demoFilterOptions;
import 'package:mally/data/transactions/transaction_json.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/transactions/transactions_controller.dart';
import 'package:mally/features/transactions/tx_form_screen.dart';
import 'package:mally/features/wallets/instruments.dart';
import 'package:mally/ui/widgets/choices.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Payment instruments on the phone (P1·S7), as the server (S4/S5) and the web (S6): an instrument says how a wallet's
/// money is reached and holds no balance. Records offer only their own wallet's active instruments — never on a
/// credit card or an archived wallet — and each side of a transfer its own; an edit keeps the record's instrument
/// even after it was archived or moved; older records (none) stay valid and show nothing extra. Illustrative data.
void main() {
  Wallet wallet(int id, String name, {String status = 'active', bool isCreditCard = false}) => Wallet(
        id: id,
        name: name,
        type: WalletType.bank,
        currency: 'EGP',
        status: status,
        color: 0xFF2563EB,
        balance: Money.parse('1000'),
        openingBalance: Money.zero,
        openingDate: DateTime(2026),
        isCreditCard: isCreditCard,
      );
  PaymentInstrument instrument(int id, int walletId, String name, {String status = 'active', int usageCount = 0, String? lastFour, InstrumentKind kind = InstrumentKind.debitCard}) =>
      PaymentInstrument(id: id, walletId: walletId, walletName: walletId == 1 ? 'حساب البنك' : 'محفظة الموبايل', kind: kind, name: name, status: status, usageCount: usageCount, lastFour: lastFour);

  final bank = wallet(1, 'حساب البنك');
  final mobile = wallet(2, 'محفظة الموبايل');
  final card = wallet(3, 'بطاقة ائتمان', isCreditCard: true);
  final old = wallet(4, 'محفظة قديمة', status: 'archived');
  final list = [
    instrument(10, 1, 'كارت البنك', lastFour: '1234', usageCount: 3),
    instrument(11, 1, 'إنستاباي', kind: InstrumentKind.instapay),
    instrument(12, 1, 'كارت قديم', status: 'archived', usageCount: 2),
    instrument(13, 1, 'تطبيق موقوف', status: 'inactive', kind: InstrumentKind.bankingApp),
    instrument(20, 2, 'تطبيق المحفظة', kind: InstrumentKind.walletApp),
  ];

  group('what a record can be linked to', () {
    test('only a wallet that is neither a credit card nor archived takes instruments', () {
      expect(takesInstruments(bank), isTrue);
      expect(takesInstruments(card), isFalse);
      expect(takesInstruments(old), isFalse);
      expect(takesInstruments(null), isFalse);
    });

    test('a new record is offered its wallet’s own active instruments only; an edit keeps its own', () {
      expect(instrumentChoices(list, bank).map((i) => i.id), [10, 11]);
      expect(instrumentChoices(list, mobile).map((i) => i.id), [20]);
      expect(instrumentChoices(list, card), isEmpty);
      expect(instrumentChoices(list, old), isEmpty);
      expect(instrumentChoices(list, bank, keepId: 12).map((i) => i.id), [12, 10, 11]);
      expect(instrumentChoices(list, bank, keepId: 10).map((i) => i.id), [10, 11]);
    });

    test('another wallet keeps the instrument only if it is one of its own active ones', () {
      expect(instrumentAfterWalletChange(list, 10, 1), 10);
      expect(instrumentAfterWalletChange(list, 10, 2), isNull);
      expect(instrumentAfterWalletChange(list, 12, 1), isNull);
      expect(instrumentAfterWalletChange(list, null, 1), isNull);
    });

    test('each side of a transfer offers its own wallet’s instruments, independently', () {
      final from = instrumentChoices(list, bank).map((i) => i.id).toSet();
      final to = instrumentChoices(list, mobile).map((i) => i.id).toSet();
      expect(from, {10, 11});
      expect(to, {20});
      expect(from.intersection(to), isEmpty);
    });

    test('the filter lists every instrument (archived too), of the chosen wallet when there is one', () {
      expect(instrumentFilterOptions(list).map((i) => i.id), [10, 11, 12, 13, 20]);
      expect(instrumentFilterOptions(list, walletId: 2).map((i) => i.id), [20]);
    });

    test('labels and what removing will do', () {
      expect(instrumentLabel(list[0]), 'كارت البنك •••• 1234');
      expect(instrumentLabel(list[3]), 'تطبيق موقوف (موقوف)');
      expect(removalMessage(list[0]).$1, contains('ستُؤرشف ولن تُحذف'));
      expect(removalMessage(list[1]).$1, contains('نهائياً'));
      expect(validLastFour('1234'), isTrue);
      expect(validLastFour(''), isTrue);
      for (final bad in ['123', '12345', '4111111111111111', '12a4']) {
        expect(validLastFour(bad), isFalse, reason: bad);
      }
    });
  });

  group('the API’s shapes', () {
    test('an instrument is read as the API sends it, and sent with no balance field', () {
      final i = PaymentInstrument.fromJson({'id': 7, 'walletId': 1, 'walletName': 'حساب البنك', 'walletCurrency': 'EGP', 'kind': 'instapay', 'name': 'إنستاباي', 'provider': null, 'lastFour': null, 'status': 'active', 'notes': null, 'usageCount': 4});
      expect((i.kind, i.usageCount, i.isActive), (InstrumentKind.instapay, 4, true));
      final body = const InstrumentInput(walletId: 1, kind: InstrumentKind.debitCard, name: ' كارت ', lastFour: '1234').toJson();
      expect(body, {'walletId': 1, 'kind': 'debit_card', 'name': 'كارت', 'provider': '', 'lastFour': '1234', 'status': 'active', 'notes': ''});
      expect(body.keys.where((k) => k.toLowerCase().contains('balance')), isEmpty);
    });

    test('a new record leaves out "none"; an edit sends it so none removes the instrument', () {
      final draft = TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 1), amount: '100', walletId: 1, refId: 2);
      expect(draft.toJson().containsKey('instrumentId'), isFalse);
      expect(draft.toJson(forEdit: true)['instrumentId'], isNull);
      expect(draft.toJson(forEdit: true).containsKey('instrumentId'), isTrue);
      final withOne = TxDraft(kind: TxKind.income, date: DateTime(2026, 12, 1), amount: '100', walletId: 1, refId: 2, instrumentId: 10);
      expect(withOne.toJson()['instrumentId'], 10);
      final transfer = TransferDraft(date: DateTime(2026, 12, 1), amount: '50', fromWalletId: 1, toWalletId: 2, fromInstrumentId: 11);
      expect(transfer.toJson(), allOf(containsPair('fromInstrumentId', 11), isNot(contains('toInstrumentId'))));
      expect(transfer.toJson(forEdit: true), containsPair('toInstrumentId', null));
    });

    test('records, transfers and statement lines read their instrument; older ones (none) read as none', () {
      Json record(Map<String, Object?> extra) => {
            'id': 1, 'date': '2026-12-01', 'amount': '100.00', 'walletId': 1, 'walletName': 'حساب البنك', 'currency': 'EGP', 'categoryId': 2, 'categoryName': 'أكل',
            'tags': const [], 'createdAt': '2026-12-01T10:00:00Z', 'updatedAt': '2026-12-01T10:00:00Z', ...extra,
          };
      final withOne = txRecordFromJson(TxKind.expense, record({'instrumentId': 10, 'instrumentName': 'كارت البنك', 'instrumentKind': 'debit_card'}));
      expect((withOne.instrumentId, withOne.instrumentName, withOne.instrumentKind), (10, 'كارت البنك', 'debit_card'));
      final older = txRecordFromJson(TxKind.expense, record({}));
      expect((older.instrumentId, older.instrumentName), (null, null));
      expect(older.amount, Money.parse('100'));

      final t = Transfer.fromJson({
        'id': 5, 'date': '2026-12-01', 'amount': '200.00', 'fromWalletId': 1, 'toWalletId': 2, 'feeAmount': '0.00', 'applyFee': false, 'createdAt': '2026-12-01T10:00:00Z', 'updatedAt': '2026-12-01T10:00:00Z',
        'fromInstrumentId': 11, 'toInstrumentId': 20, 'fromInstrumentName': 'إنستاباي', 'toInstrumentName': 'تطبيق المحفظة',
      });
      expect((t.fromInstrumentId, t.toInstrumentId, t.fromInstrumentName, t.toInstrumentName), (11, 20, 'إنستاباي', 'تطبيق المحفظة'));

      final line = ledgerMovementFromJson({'kind': 'transfer_out', 'sourceId': 5, 'walletId': 1, 'walletName': 'حساب البنك', 'date': '2026-12-01', 'amount': '200.00', 'instrumentName': 'إنستاباي'});
      expect(line.instrumentName, 'إنستاباي');
    });

    test('the list filters by instrument, kept across pages; the filter counts on the badge', () {
      final q = const TxQuery(kind: TxKind.expense, year: 2026, month: 12, instrumentId: 10);
      expect(q.toParameters()['instrumentId'], '10');
      expect(q.atPage(2).toParameters()['instrumentId'], '10');
      expect(const TxQuery(kind: TxKind.expense, year: 2026, month: 12).toParameters().containsKey('instrumentId'), isFalse);
      expect(const TxFilters(instrumentId: 10).count, 1);
      expect(const TxFilters(instrumentId: 10).copyWith(instrumentId: () => null).instrumentId, isNull);
    });
  });

  group('the demo answers as the server', () {
    late AppRepositories repos;
    setUp(() => repos = demoRepos(transactionsLatency: Duration.zero));

    test('an instrument of another wallet, inactive or archived is refused on its own field; none moves money', () async {
      final writes = repos.writes;
      Future<Object?> refusal(Future<Object?> Function() call) async {
        try {
          await call();
          return null;
        } on WriteFailure catch (e) {
          return e;
        }
      }

      final wrongWallet = await refusal(() => writes.createTx(TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 1), amount: '10', walletId: 1, refId: 1, instrumentId: 501), requestId: 'r1'));
      expect((wrongWallet as WriteFailure).fields.keys, ['instrumentId']);
      expect(wrongWallet.message, contains('مربوطة بـ«البنك»'));
      final archived = await refusal(() => writes.createTx(TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 1), amount: '10', walletId: 2, refId: 1, instrumentId: 503), requestId: 'r2'));
      expect((archived as WriteFailure).message, contains('مؤرشفة'));
      // A transfer: each side checked on its own.
      final fromSide = await refusal(() => writes.createTransfer(TransferDraft(date: DateTime(2026, 12, 1), amount: '10', fromWalletId: 1, toWalletId: 2, fromInstrumentId: 501), requestId: 'r3'));
      expect((fromSide as WriteFailure).fields.keys, ['fromInstrumentId']);
      final toSide = await refusal(() => writes.createTransfer(TransferDraft(date: DateTime(2026, 12, 1), amount: '10', fromWalletId: 2, toWalletId: 1, toInstrumentId: 502), requestId: 'r4'));
      expect((toSide as WriteFailure).fields.keys, ['toInstrumentId']);
    });

    test('a record keeps its instrument when saved again, even archived since', () async {
      final made = await repos.writes.createTx(TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 1), amount: '10', walletId: 2, refId: 1, instrumentId: 502), requestId: 'k1');
      expect(made.instrumentName, 'تطبيق البنك');
      await repos.instruments.archive(502);
      final again = await repos.writes.updateTx(made.id, TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 1), amount: '10', walletId: 2, refId: 1, instrumentId: 502, notes: 'تعديل'));
      expect((again.instrumentId, again.notes), (502, 'تعديل'));
    });

    test('never on a credit card or an archived wallet; a name once per wallet; one in use archived when removed', () async {
      final instruments = DemoInstrumentsRepository(wallets: () async => [bank, card, old], seed: const [], latency: Duration.zero);
      await expectLater(instruments.create(const InstrumentInput(walletId: 3, kind: InstrumentKind.debitCard, name: 'x')), throwsA(isA<WriteFailure>()));
      await expectLater(instruments.create(const InstrumentInput(walletId: 4, kind: InstrumentKind.other, name: 'x')), throwsA(isA<WriteFailure>()));
      final a = await instruments.create(const InstrumentInput(walletId: 1, kind: InstrumentKind.bankingApp, name: 'التطبيق'));
      await expectLater(instruments.create(const InstrumentInput(walletId: 1, kind: InstrumentKind.other, name: ' التطبيق ')), throwsA(isA<WriteFailure>()));
      instruments.usage[a.id] = 1;
      final removed = await instruments.remove(a.id);
      expect((removed.deleted, removed.instrument?.status), (false, 'archived'));
      final unused = await instruments.create(const InstrumentInput(walletId: 1, kind: InstrumentKind.other, name: 'غير مستخدمة'));
      expect((await instruments.remove(unused.id)).deleted, isTrue);
    });
  });

  group('screens', () {
    Future<void> host(WidgetTester tester, Widget child, {AppRepositories? repos, Locale locale = const Locale('ar'), bool settle = true}) async {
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
            // A form is a screen of its own (it scrolls itself); a section sits in a scrolling page.
            home: settle ? Scaffold(body: SingleChildScrollView(child: child)) : child,
          ),
        ),
      ));
      if (settle) await tester.pumpAndSettle();
    }

    /// The forms keep a field's cursor blinking (it never settles): a bounded number of frames instead.
    Future<void> steps(WidgetTester tester, [int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    WalletInstrumentsCard cardOf(Wallet w, List<PaymentInstrument>? items) =>
        WalletInstrumentsCard(wallet: w, instruments: items, onAdd: () {}, onEdit: (_) {}, onArchive: (_) {}, onRemove: (_) {});

    testWidgets('a wallet’s instruments: kind, last four, use count; archived hidden until asked; no amount anywhere', (tester) async {
      await host(tester, cardOf(bank, instrumentsOf(list, 1)));
      expect(find.text('وسائل الدفع'), findsOneWidget);
      expect(find.text('كارت البنك •••• 1234'), findsOneWidget);
      expect(find.textContaining('بطاقة خصم مباشر · 3 عملية'), findsOneWidget);
      expect(find.textContaining('غير مستخدمة'), findsWidgets);
      expect(find.text('كارت قديم'), findsNothing);
      expect(find.textContaining('بدون رصيد خاص بها'), findsOneWidget);
      expect(find.textContaining('EGP'), findsNothing);
      await tester.tap(find.text('عرض المؤرشفة (1)'));
      await tester.pumpAndSettle();
      expect(find.text('كارت قديم'), findsOneWidget);
      expect(find.byTooltip('أرشفة كارت قديم'), findsNothing);
      expect(find.byTooltip('أرشفة كارت البنك'), findsOneWidget);
    });

    testWidgets('an archived wallet takes no new instrument; a credit card shows no section at all', (tester) async {
      await host(tester, cardOf(old, const []));
      expect(find.text('إضافة'), findsNothing);
      expect(find.text('المحفظة مؤرشفة — لا تُضاف لها وسائل دفع جديدة.'), findsOneWidget);
      await host(tester, WalletInstrumentsSection(wallet: card));
      expect(find.text('وسائل الدفع'), findsNothing);
    });

    testWidgets('the picker: none first, then the wallet’s active instruments; nothing on a card or a wallet without', (tester) async {
      await host(tester, InstrumentPicker(instruments: list, wallet: bank, value: null, onChanged: (_) {}));
      expect(find.text('بدون وسيلة دفع'), findsOneWidget);
      expect(find.text('كارت البنك •••• 1234'), findsOneWidget);
      expect(find.text('إنستاباي'), findsOneWidget);
      expect(find.text('كارت قديم'), findsNothing);
      expect(find.text('تطبيق المحفظة'), findsNothing);
      expect(find.textContaining('الرصيد يتغير في المحفظة وحدها'), findsOneWidget);
      for (final w in [card, old, wallet(9, 'كاش')]) {
        await host(tester, InstrumentPicker(instruments: list, wallet: w, value: null, onChanged: (_) {}));
        expect(find.text('بدون وسيلة دفع'), findsNothing, reason: w.name);
      }
    });

    testWidgets('English: the new texts in English, the account’s own names as written', (tester) async {
      await tester.runAsync(() => loadServerEnglish(rootBundle));
      await host(tester, InstrumentPicker(instruments: list, wallet: bank, value: null, onChanged: (_) {}), locale: const Locale('en'));
      expect(find.text('Payment method'), findsOneWidget);
      expect(find.text('No payment method'), findsOneWidget);
      expect(find.textContaining("Only the wallet's balance changes."), findsOneWidget);
      expect(find.text('كارت البنك •••• 1234'), findsOneWidget);
      await host(tester, cardOf(bank, instrumentsOf(list, 1)), locale: const Locale('en'));
      expect(find.text('Payment methods'), findsOneWidget);
      expect(find.textContaining('Debit card'), findsWidgets);
      expect(find.textContaining('Not used'), findsWidgets);
      await host(tester, cardOf(old, const []), locale: const Locale('en'));
      expect(find.text('The wallet is archived — no new payment methods can be added to it.'), findsOneWidget);
    });

    testWidgets('an expense paid by the bank’s card: one list, the card chooses its wallet with it; the wallet’s money only', (tester) async {
      final repos = demoRepos(transactionsLatency: Duration.zero);
      // No wallet chosen yet.
      await host(tester, const TxFormScreen(), repos: repos, settle: false);
      await steps(tester, 12);
      await tester.enterText(find.byType(TextField).first, '125');
      final category = demoFilterOptions.categories.first.name;
      await tester.ensureVisible(find.text(category).first);
      await tester.tap(find.text(category).first);
      await steps(tester);
      // «دفعت من»: each wallet, then its own active cards / apps (never the archived one).
      expect(find.text('دفعت من'), findsOneWidget);
      expect(find.text('البنك · كارت قديم •••• 1100'), findsNothing);
      expect(find.text('بدون وسيلة دفع'), findsNothing);
      // Tapping the card chooses the bank account with it.
      await tester.ensureVisible(find.text('البنك · كارت البنك •••• 4821'));
      await tester.tap(find.text('البنك · كارت البنك •••• 4821'));
      await steps(tester);
      expect(find.textContaining('الرصيد الحالي'), findsOneWidget);
      await tester.ensureVisible(find.byType(PrimaryButton).last);
      await tester.tap(find.byType(PrimaryButton).last);
      await steps(tester, 15);
      final now = DateTime.now();
      // Read outside the test's fake clock (the demo answers after a timer).
      final page = (await tester.runAsync(() => repos.transactions.fetchPage(TxQuery(kind: TxKind.expense, year: now.year, month: now.month, instrumentId: 501))))!;
      expect(page.items.map((r) => (r.amount, r.walletId, r.instrumentName)), [(Money.parse('125'), 2, 'كارت البنك')]);
    });

    testWidgets('tapping the wallet itself lets the card go; another wallet without any offers the wallet alone', (tester) async {
      final repos = demoRepos(transactionsLatency: Duration.zero);
      await host(tester, const TxFormScreen(walletId: 2), repos: repos, settle: false);
      await steps(tester, 12);
      await tester.ensureVisible(find.text('البنك · كارت البنك •••• 4821'));
      await tester.tap(find.text('البنك · كارت البنك •••• 4821'));
      await steps(tester);
      expect(tester.widget<ChoicePill>(find.widgetWithText(ChoicePill, 'البنك · كارت البنك •••• 4821')).selected, isTrue);
      await tester.ensureVisible(find.widgetWithText(ChoicePill, 'البنك'));
      await tester.tap(find.widgetWithText(ChoicePill, 'البنك'));
      await steps(tester);
      expect(tester.widget<ChoicePill>(find.widgetWithText(ChoicePill, 'البنك · كارت البنك •••• 4821')).selected, isFalse);
      expect(tester.widget<ChoicePill>(find.widgetWithText(ChoicePill, 'البنك')).selected, isTrue);
      expect(find.textContaining('كاش ·'), findsNothing);
    });

    testWidgets('a transfer: each side lists its wallets with their cards / apps; the destination never the source', (tester) async {
      final repos = demoRepos(transactionsLatency: Duration.zero);
      await host(tester, const TxFormScreen(kind: FormKind.transfer, walletId: 2), repos: repos, settle: false);
      await steps(tester, 12);
      // The bank (the source) is offered with its card on the source side only.
      expect(find.text('البنك · كارت البنك •••• 4821'), findsOneWidget);
      await tester.ensureVisible(find.text('كاش').last);
      await tester.tap(find.text('كاش').last);
      await steps(tester);
      // Swapped: cash is the source, the bank the destination — now offered on both sides.
      await tester.tap(find.byTooltip('تبديل المحفظتين'));
      await steps(tester);
      expect(find.text('البنك · كارت البنك •••• 4821'), findsNWidgets(2));
    });
  });
}
