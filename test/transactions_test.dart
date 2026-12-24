import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';

import 'helpers.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/period/period.dart';
import 'package:mally/data/dashboard/dashboard_repository.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transactions_repository.dart';
import 'package:mally/features/transactions/transactions_controller.dart';
import 'package:mally/features/transactions/widgets/filter_sheet.dart';
import 'package:mally/features/transactions/widgets/tx_row.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// «العمليات»: the controller against the demo server (fixed clock), then the
/// screen at phone widths, both languages, both themes, every state.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  group('controller', () {
    final clock = DateTime(2026, 12, 20, 12);
    late SelectedPeriod period;
    late DemoTransactionsRepository repository;
    late TransactionsController controller;

    setUp(() {
      period = SelectedPeriod(clock: () => clock);
      repository = DemoTransactionsRepository(latency: Duration.zero, clock: () => clock);
      controller = TransactionsController(repository, period)..start();
    });
    tearDown(() {
      controller.dispose();
      period.dispose();
    });

    Future<ResultsReady> settled() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
        final r = controller.results.value;
        if (r is ResultsReady && !r.stale && !r.loadingMore) return r;
      }
      fail('results did not settle: ${controller.results.value}');
    }

    int rows(ResultsReady r) => r.groups.fold(0, (n, g) => n + g.items.length);

    test('«الكل» is every movement of the month, newest day first, grouped by day', () async {
      final r = await settled();
      expect(r.fromLedger, isTrue);
      final ledger = await repository.fetchLedger(year: 2026, month: 12);
      expect(r.total, ledger.length);
      expect(rows(r), ledger.length);
      final days = r.groups.map((g) => g.date).toList();
      expect(days, [...days]..sort((a, b) => b.compareTo(a)));
      expect(days.toSet().length, days.length, reason: 'one group per day');
    });

    test('transfers and loans/debts chips keep only their kinds', () async {
      await settled();
      controller.setChip(TypeChip.transfer);
      var r = await settled();
      expect(r.groups.expand((g) => g.items).map((i) => i.kind).toSet(), {MovementKind.transferIn, MovementKind.transferOut});
      controller.setChip(TypeChip.settle);
      r = await settled();
      expect(r.groups.expand((g) => g.items).map((i) => i.kind).toSet(), {MovementKind.loanGiven, MovementKind.debtRepayment});
    });

    test('expenses come page after page; totals are the server\'s, over every page', () async {
      await settled();
      period.shift(-1); // a whole month: more than one page
      controller.setChip(TypeChip.expense);
      var r = await settled();
      expect(r.fromLedger, isFalse);
      expect(r.total, greaterThan(TransactionsController.pageSize), reason: 'the demo month has more than one page');
      expect(rows(r), TransactionsController.pageSize);
      expect(r.hasMore, isTrue);
      final all = await repository.fetchPage(const TxQuery(kind: TxKind.expense, year: 2026, month: 11, pageSize: 100));
      expect(r.totals!.single.amount, all.items.fold(Money.zero, (Money s, e) => s + e.amount));
      while (r.hasMore) {
        await controller.loadMore();
        r = await settled();
      }
      expect(rows(r), r.total);
      expect(r.groups.expand((g) => g.items).every((i) => i.kind == MovementKind.expense), isTrue);
    });

    test('search waits for a pause, then asks the server; clearing shows everything again', () async {
      await settled();
      controller.setChip(TypeChip.expense);
      final everything = (await settled()).total;
      controller.setSearch('سوبر');
      expect(controller.filters.value.search, 'سوبر');
      await Future<void>.delayed(TransactionsController.searchPause + const Duration(milliseconds: 50));
      final r = await settled();
      expect(r.total, lessThan(everything));
      for (final item in r.groups.expand((g) => g.items)) {
        expect((item as RecordItem).record.description, contains('سوبر'));
      }
      controller.clearAll();
      expect((await settled()).total, everything);
      expect(controller.filters.value.any, isFalse);
    });

    test('a category and a tag filter on the server; changing the chip drops the category', () async {
      await settled();
      controller
        ..setChip(TypeChip.expense)
        ..setRef(1) // بقالة
        ..toggleTag(2); // البيت
      final r = await settled();
      expect(controller.filters.value.count, 2);
      for (final item in r.groups.expand((g) => g.items)) {
        final record = (item as RecordItem).record;
        expect(record.refId, 1);
        expect(record.tags.map((t) => t.id), contains(2));
      }
      controller.setChip(TypeChip.income);
      expect(controller.filters.value.refId, isNull);
      expect(controller.filters.value.tagIds, [2]);
      controller.setChip(TypeChip.all);
      expect(controller.filters.value.tagIds, isEmpty, reason: 'tags only filter income and expenses');
    });

    test('a wallet filters the movements on the phone', () async {
      await settled();
      controller.setWallet(1);
      final r = await settled();
      expect(r.groups.expand((g) => g.items).every((i) => (i as MovementItem).movement.walletId == 1), isTrue);
    });

    test('the month follows the shared period; no month after the current one', () async {
      expect(controller.summary.value, isA<SummaryLoading>());
      await settled();
      expect(period.shift(1), isFalse);
      expect(period.shift(-1), isTrue);
      final r = await settled();
      expect(r.groups.first.date.month, 11);
      final summary = controller.summary.value as SummaryReady;
      expect(summary.period, const MonthPeriod(2026, 11));
      expect(summary.totals.net, summary.totals.totalIncome - summary.totals.totalExpenses);
    });

    test('a record opened from the movements is read from the server', () async {
      final r = await settled();
      final movement = r.groups.expand((g) => g.items).whereType<MovementItem>().firstWhere((i) => i.kind == MovementKind.expense).movement;
      final record = await repository.fetchRecord(TxKind.expense, movement.sourceId);
      expect(record.amount, movement.amount);
      expect(() => repository.fetchRecord(TxKind.expense, -1), throwsA(isA<TransactionsLoadFailure>()));
    });
  });

  // ---------------------------------------------------------------- the screen

  Future<void> pumpApp(WidgetTester tester, {double width = 390, DemoScenario scenario = DemoScenario.data, Brightness phone = Brightness.dark}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(MallyApp(repositories: demoRepos(scenario: scenario)));
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  /// «العمليات» is the first row of «المزيد»; [page] null stays on the dashboard.
  Future<void> signInAndOpenTransactions(WidgetTester tester, {String more = 'المزيد', String? page = 'العمليات'}) async {
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    if (page == null) return;
    await tester.tap(find.text(more));
    await settle(tester);
    await tester.tap(find.text(page));
    await settle(tester);
  }

  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    testWidgets('transactions at ${width.toInt()} dp: chips, search, filters, details', (tester) async {
      await pumpApp(tester, width: width);
      await signInAndOpenTransactions(tester);
      expect(find.text('العمليات'), findsOneWidget); // its title: a page of its own, over the tabs
      expect(find.text('كل الحركات'), findsOneWidget);
      expect(find.byType(TxRow), findsWidgets);
      expect(find.text('بيانات تجريبية'), findsOneWidget);

      // Expenses: the server's list.
      await tester.tap(find.text('مصروفات'));
      await settle(tester);
      expect(find.byType(TxRow), findsWidgets);
      expect(find.textContaining('تعرض هذه القائمة'), findsNothing); // the ledger notice is for the movements

      // A row opens its details.
      await tester.tap(find.byType(TxRow).first);
      await tester.pumpAndSettle();
      expect(find.text('تفاصيل المصروف'), findsOneWidget);
      Navigator.of(tester.element(find.text('تفاصيل المصروف'))).pop();
      await tester.pumpAndSettle();

      // Filters: a category, then the badge and «مسح الفلاتر».
      await tester.tap(find.byTooltip('الفلاتر'));
      await tester.pumpAndSettle();
      expect(find.text('كل التصنيفات'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilterChoice, 'فواتير'));
      await settle(tester);
      expect(find.byTooltip('الفلاتر (1 مفعّل)'), findsOneWidget);
      await tester.tap(find.textContaining('عرض'));
      await tester.pumpAndSettle();
      expect(find.text('مسح الفلاتر'), findsOneWidget);
      await tester.tap(find.text('مسح الفلاتر'));
      await settle(tester);
      expect(find.byTooltip('الفلاتر'), findsOneWidget);

      // Search: no match says so, and clears.
      await tester.enterText(find.byType(TextField), 'zzzz');
      await settle(tester);
      expect(find.text('لا توجد نتائج'), findsOneWidget);
      await tester.tap(find.byTooltip('مسح البحث'));
      await settle(tester);
      expect(find.text('لا توجد نتائج'), findsNothing);

      // Scrolling to the end of the list.
      await tester.fling(find.byType(Scrollable).last, const Offset(0, -3000), 3000);
      await settle(tester);
    });
  }

  testWidgets('English, light: labels, chips and details', (tester) async {
    await pumpApp(tester, width: 360, phone: Brightness.light);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await signInAndOpenTransactions(tester, more: 'More', page: 'Transactions');
    expect(find.text('All movements'), findsOneWidget);
    expect(find.text('Today'), findsNothing); // headings read «Today · Dec 5» etc.
    expect(find.textContaining('Today ·'), findsOneWidget);
    await tester.tap(find.text('Income').first); // the chip (the summary says «Income» too)
    await settle(tester);
    await tester.tap(find.byType(TxRow).first);
    await tester.pumpAndSettle();
    expect(find.text('Income details'), findsOneWidget);
  });

  testWidgets('the month swiped on the dashboard is the month of «العمليات»', (tester) async {
    await pumpApp(tester);
    await signInAndOpenTransactions(tester, page: null);
    await tester.fling(find.text('إجمالي أرصدة المحافظ'), const Offset(-300, 0), 1500); // RTL: the earlier month
    await settle(tester);
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    const arabicMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    await tester.tap(find.text('العمليات'));
    await settle(tester);
    expect(find.text('${arabicMonths[previous.month - 1]} ${previous.year}'), findsWidgets);
    // Back closes it (on «المزيد», where it was opened), then goes home.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('ابحث في كل سجلاتك'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget);
  });

  testWidgets('empty account: «no transactions» with a way to add one', (tester) async {
    await pumpApp(tester, scenario: DemoScenario.empty, width: 320);
    await signInAndOpenTransactions(tester);
    expect(find.textContaining('لا توجد عمليات في'), findsOneWidget);
    expect(find.text('إضافة مصروف'), findsOneWidget);
  });

  testWidgets('load failure: the error state, and retry tries again', (tester) async {
    await pumpApp(tester, scenario: DemoScenario.error, width: 320);
    await signInAndOpenTransactions(tester);
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
    expect(find.text('تعذر تحميل ملخص الشهر'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة').last);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('تعذر تحميل البيانات'), findsNothing); // loading again
    await settle(tester);
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
  });
}
