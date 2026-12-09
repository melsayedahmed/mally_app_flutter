import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/dashboard/dashboard_models.dart';
import 'package:mally/data/dashboard/dashboard_repository.dart';
import 'package:mally/features/dashboard/widgets/daily_spending.dart';
import 'package:material_ui/material_ui.dart';

import 'parity_fakes.dart';

/// «المصروف اليومي» on the home page (the web's ExpenseCalendar): the overview's calendar read day by day, today's
/// expenses, the month's highest day, and each day shaded by how much was spent.
void main() {
  Map<String, Object?> cell(String date, int day, String total, int count) => {'date': date, 'day': day, 'total': total, 'count': count};

  test('read from the overview: every day of the month, the blanks outside it left out', () async {
    final api = FixtureApi();
    api.routes['GET /dashboard/overview'] = (_, _) => {
          'kpis': {'totalWalletBalance': '1000.00', 'creditCardDebt': '0.00', 'monthlyIncome': '0.00', 'monthlyExpenses': '450.00', 'net': '-450.00'},
          'savings': {'state': 'deficit', 'ratePercent': null},
          'comparison': <Object?>[],
          'wallets': <Object?>[],
          'budgetTotals': {'totalActual': '0.00', 'totalBudget': '0.00', 'overallUsagePercent': null, 'overallStatus': 'normal', 'budgetedCount': 0},
          'budgetAlerts': {'overBudget': <Object?>[], 'nearLimit': <Object?>[]},
          'investments': {'certificates': <String, Object?>{}},
          'expensesByCategory': <Object?>[],
          'calendar': {
            'weekdayLabels': ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'],
            'weeks': [
              [null, null, null, cell('2026-12-01', 1, '0.00', 0), cell('2026-12-02', 2, '450.00', 2), cell('2026-12-03', 3, '0.00', 0), cell('2026-12-04', 4, '0.00', 0)],
            ],
            'max': '450.00',
          },
        };
    final data = await ApiDashboardRepository(api).fetchOverview(year: 2026, month: 12);
    expect(data.days.map((d) => (d.date.day, d.total.formatAbs(), d.count)), [(1, '0.00', 0), (2, '450.00', 2), (3, '0.00', 0), (4, '0.00', 0)]);
  });

  test('shading: nothing, then four steps up to the highest day (the web’s level)', () {
    final max = Money.parse('400');
    expect([for (final v in ['0', '50', '100', '150', '300', '400']) DailySpendingCard.level(Money.parse(v), max)], [0, 1, 1, 2, 3, 4]);
    expect(DailySpendingCard.level(Money.parse('10'), Money.zero), 0);
  });

  testWidgets('today, the highest day, the month on a Saturday-first grid, a day’s details on a tap', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final days = [
      for (var d = 1; d <= 31; d++)
        DaySpending(date: DateTime(2026, 12, d), total: Money.parse(d == 9 ? '125.50' : d == 4 ? '1200.00' : '0'), count: d == 9 ? 2 : d == 4 ? 1 : 0),
    ];
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: SingleChildScrollView(child: DailySpendingCard(days: days, currency: 'EGP', today: DateTime(2026, 12, 9)))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('مصروف النهارده'), findsOneWidget);
    expect(find.text('2 عملية'), findsOneWidget);
    expect(find.text('أعلى يوم'), findsOneWidget);
    expect(find.textContaining('4 ديسمبر'), findsOneWidget);
    expect(find.text('1,200'), findsOneWidget); // the cell, whole pounds without ".00"
    expect(find.text('31'), findsOneWidget);
    await tester.tap(find.text('125.50').last); // the 9th's cell (the first is today's figure)
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('(2 عملية)'), findsOneWidget);
  });
}
