import 'extras_modules.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../data/settlements/settlements_repository.dart';
import '../data/transactions/transaction_models.dart';
import '../features/associations/associations_screen.dart';
import '../features/cards/cards_screen.dart';
import '../features/installments/installments_screen.dart';
import '../features/more/more_screen.dart';
import '../features/quick_add/quick_add_sheet.dart';
import '../features/recurring/recurring_screens.dart';
import '../features/settlements/settlement_form_screen.dart';
import '../features/settlements/settlements_screen.dart';
import '../core/period/period.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/payday/payday_screen.dart';
import '../features/planning/budget_screen.dart';
import '../features/planning/income_plan_screen.dart';
import '../features/reports/export_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/insights/insights_screens.dart';
import '../features/investments/goals_screen.dart';
import '../features/investments/investments_screens.dart';
import '../features/wealth/assets_screens.dart';
import '../features/wealth/certificates_screens.dart';
import '../features/wealth/gold_screens.dart';
import '../features/wealth/net_worth_screen.dart';
import '../features/wealth/zakat_screen.dart';
import 'app_shell.dart';
import 'parity_modules.dart';
import 'navigation.dart';

bool _registered = false;

/// Wires the obligations modules into the shell: their entries in «المزيد»
/// and «+», the ledger movements they manage, their search hits and web links.
/// Called once at launch.
void registerModules() {
  if (_registered) return;
  _registered = true;

  // ---------------------------------------------------------------- «العمليات» (first in «المزيد»)
  dailyEntries.add(MoreEntry(icon: LucideIcons.list, label: 'العمليات', hint: 'كل اللي دخل وطلع في الشهر، يوم بيوم', open: (c) => ShellNavigation.reach(c)?.openTransactions()));

  // ---------------------------------------------------------------- loans & debts
  void openList(BuildContext context, SettlementKind kind) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettlementsScreen(kind: kind)));
  obligationEntries.add(MoreEntry(icon: LucideIcons.handCoins, label: 'السلف والديون', hint: 'ما أعطيته وما عليك', open: (c) => openList(c, SettlementKind.loan)));
  quickAddExtras.addAll([
    QuickAction(label: 'سلفة', hint: 'أعطيت لحد', icon: LucideIcons.handCoins, tone: 2, open: (c) => openSettlementForm(c, kind: SettlementKind.loan)),
    QuickAction(label: 'دين', hint: 'أخذت من حد', icon: LucideIcons.landmark, tone: 2, open: (c) => openSettlementForm(c, kind: SettlementKind.debt)),
  ]);
  for (final kind in [MovementKind.loanGiven, MovementKind.loanRepaymentReceived]) {
    movementOpeners[kind] = (c, m) => kind == MovementKind.loanGiven ? openSettlement(c, SettlementKind.loan, m.sourceId) : openList(c, SettlementKind.loan);
  }
  for (final kind in [MovementKind.debtReceived, MovementKind.debtRepayment]) {
    movementOpeners[kind] = (c, m) => kind == MovementKind.debtReceived ? openSettlement(c, SettlementKind.debt, m.sourceId) : openList(c, SettlementKind.debt);
  }
  recordOpeners['loan'] = (c, id) => openSettlement(c, SettlementKind.loan, id);
  recordOpeners['debt'] = (c, id) => openSettlement(c, SettlementKind.debt, id);
  moduleLinks['/loans'] = (c, _) async => openList(c, SettlementKind.loan);
  moduleLinks['/debts'] = (c, _) async => openList(c, SettlementKind.debt);

  // ---------------------------------------------------------------- credit cards
  void openCards(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CardsScreen()));
  // «الالتزامات» order: the cards, the installment plans, then loans and debts, associations, recurring.
  obligationEntries.insert(0, MoreEntry(icon: LucideIcons.creditCard, label: 'بطاقات الائتمان', hint: 'المستحق والمتاح ومواعيد السداد', open: openCards));
  recordOpeners['card'] = openCard;
  movementOpeners[MovementKind.cardExternalPayment] = (c, _) => openCards(c);
  // ---------------------------------------------------------------- associations
  void openAssociations(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AssociationsScreen()));
  obligationEntries.add(MoreEntry(icon: LucideIcons.users, label: 'الجمعيات', hint: 'الأقساط ودورك في القبض', open: openAssociations));
  recordOpeners['association'] = openAssociation;
  movementOpeners[MovementKind.associationPayout] = (c, _) => openAssociations(c);
  moduleLinks['/associations'] = (c, uri) async {
    final id = int.tryParse(uri.queryParameters['association'] ?? (uri.pathSegments.length >= 2 ? uri.pathSegments[1] : ''));
    if (id != null) return openAssociation(c, id);
    openAssociations(c);
  };

  // ---------------------------------------------------------------- recurring transactions
  void openRecurringList(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RecurringScreen()));
  obligationEntries.add(MoreEntry(icon: LucideIcons.repeat, label: 'المعاملات المتكررة', hint: 'الاشتراكات والفواتير والمرتب', open: openRecurringList));
  recordOpeners['recurring'] = openRecurring;
  moduleLinks['/recurring-transactions'] = (c, uri) async {
    final id = int.tryParse(uri.queryParameters['id'] ?? '');
    if (id != null) return openRecurring(c, id);
    openRecurringList(c);
  };

  // ---------------------------------------------------------------- installment plans
  void openPlans(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const InstallmentsScreen()));
  obligationEntries.insert(1, MoreEntry(icon: LucideIcons.calendarClock, label: 'خطط التقسيط', hint: 'الأقساط المدفوعة والمتبقية', open: openPlans));
  recordOpeners['installment'] = openPlan;

  moduleLinks['/credit-cards'] = (c, uri) async {
    if (uri.pathSegments.length >= 2 && uri.pathSegments[1] == 'installments') {
      final planId = uri.pathSegments.length >= 3 ? int.tryParse(uri.pathSegments[2]) : null;
      return planId == null ? openPlans(c) : openPlan(c, planId);
    }
    final id = uri.pathSegments.length >= 2 ? int.tryParse(uri.pathSegments[1]) : null;
    if (id != null) return openCard(c, id);
    openCards(c);
  };

  // ---------------------------------------------------------------- P3: planning & reports
  MonthPeriod month(BuildContext c) => ShellNavigation.maybeOf(c)?.period.value ?? MonthPeriod.of(DateTime.now());
  Future<void> push(BuildContext c, Widget screen) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => screen));
  void openBudget(BuildContext c) => push(c, BudgetScreen(initial: month(c)));
  void openIncomePlan(BuildContext c) => push(c, IncomePlanScreen(year: month(c).year, selectedMonth: month(c).month));
  void openPayday(BuildContext c) => push(c, const PaydayScreen());
  void openCalendar(BuildContext c, {int? task, bool tasks = false}) => push(c, CalendarScreen(openTask: task, tasksFirst: tasks));
  void openReports(BuildContext c, [String tab = 'monthly']) => push(c, ReportsScreen(initial: month(c), tab: tab));
  void openExport(BuildContext c) => push(c, const ExportScreen());
  planningEntries.addAll([
    MoreEntry(icon: LucideIcons.piggyBank, label: 'الميزانية الشهرية', hint: 'حد لكل تصنيف مقابل ما صرفته', open: openBudget),
    MoreEntry(icon: LucideIcons.banknote, label: 'يوم القبض', hint: 'جدول المرتب والخصومات وخطة كل قبض', open: openPayday),
    MoreEntry(icon: LucideIcons.trendingUp, label: 'تخطيط الدخل', hint: 'الدخل المتوقع لكل شهر مقابل الفعلي', open: openIncomePlan),
    MoreEntry(icon: LucideIcons.calendarRange, label: 'التقويم المالي', hint: 'كل مواعيدك المالية ومهامك', open: openCalendar),
  ]);
  analysisEntries.add(MoreEntry(icon: LucideIcons.chartColumn, label: 'التقارير', hint: 'الشهري والسنوي والمالي الدقيق وصافي السيولة', open: openReports));
  dataEntries.add(MoreEntry(icon: LucideIcons.download, label: 'تصدير البيانات', hint: 'Excel وCSV وPDF للمشاركة', open: openExport));
  moduleLinks['/budget'] = (c, _) async => openBudget(c);
  moduleLinks['/income-planning'] = (c, _) async => openIncomePlan(c);
  moduleLinks['/payday'] = (c, _) async => openPayday(c);
  moduleLinks['/calendar'] = (c, uri) async => openCalendar(c, task: int.tryParse(uri.queryParameters['task'] ?? ''));
  moduleLinks['/tasks'] = (c, _) async => openCalendar(c, tasks: true);
  moduleLinks['/reports'] = (c, uri) async {
    final tab = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    return openReports(c, switch (tab) { 'annual' => 'annual', 'financial' => 'financial', 'liquidity' => 'liquidity', _ => 'monthly' });
  };
  moduleLinks['/import-export'] = (c, _) async => openExport(c);
  recordOpeners['task'] = (c, id) async => openCalendar(c, task: id);

  // ---------------------------------------------------------------- P4: wealth & investments
  int? idIn(Uri uri) => int.tryParse(uri.queryParameters['id'] ?? (uri.pathSegments.length >= 2 ? uri.pathSegments[1] : ''));
  wealthEntries.addAll([
    MoreEntry(icon: LucideIcons.scale, label: 'صافي الثروة', hint: 'الأصول والالتزامات وصافي السيولة', open: (c) => push(c, const NetWorthScreen())),
    MoreEntry(icon: LucideIcons.chartCandlestick, label: 'الاستثمارات', hint: 'المحافظ والأسهم والسوق وذكاء الاستثمار', open: (c) => push(c, const InvestmentsScreen())),
    MoreEntry(icon: LucideIcons.gem, label: 'الذهب والفضة', hint: 'القطع والأسعار والأرباح', open: (c) => push(c, const GoldScreen())),
    MoreEntry(icon: LucideIcons.landmark, label: 'الشهادات والودائع', hint: 'العوائد والاستحقاق', open: (c) => push(c, const CertificatesScreen())),
    MoreEntry(icon: LucideIcons.building2, label: 'الأصول والممتلكات', hint: 'العقارات والسيارات والتايم شير', open: (c) => push(c, const AssetsScreen())),
    MoreEntry(icon: LucideIcons.target, label: 'الأهداف الاستثمارية', hint: 'المستهدف والتقدم', open: (c) => push(c, const GoalsScreen())),
    MoreEntry(icon: LucideIcons.handHeart, label: 'الزكاة', hint: 'النصاب والحول والمبلغ التقديري', open: (c) => push(c, const ZakatScreen())),
  ]);
  moduleLinks['/net-worth'] = (c, _) async => push(c, const NetWorthScreen());
  moduleLinks['/investments'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    if (seg == 'goals') return push(c, const GoalsScreen());
    if (seg == 'watchlist') return push(c, const WatchlistScreen());
    if (seg == 'realized') return push(c, const RealizedScreen());
    final id = int.tryParse(seg);
    return push(c, id == null ? const InvestmentsScreen() : PortfolioScreen(id: id));
  };
  moduleLinks['/gold'] = (c, uri) async => push(c, GoldScreen(metal: uri.queryParameters['metal'] == 'silver' ? 'silver' : 'gold'));
  moduleLinks['/certificates'] = (c, uri) async {
    final id = idIn(uri);
    return push(c, id == null ? const CertificatesScreen() : CertificateScreen(id: id));
  };
  moduleLinks['/assets'] = (c, uri) async {
    final id = idIn(uri);
    return push(c, id == null ? const AssetsScreen() : AssetScreen(id: id));
  };
  moduleLinks['/zakat'] = (c, _) async => push(c, const ZakatScreen());
  recordOpeners['certificate'] = (c, id) => push(c, CertificateScreen(id: id));
  recordOpeners['asset'] = (c, id) => push(c, AssetScreen(id: id));

  // ---------------------------------------------------------------- P5: financial intelligence
  analysisEntries.add(MoreEntry(icon: LucideIcons.sparkles, label: 'التحليل', hint: 'ملخص الشهر وتوقع التدفق النقدي والصحة المالية', open: (c) => push(c, const AnalysisScreen())));
  alertEntries.add(MoreEntry(icon: LucideIcons.siren, label: 'التنبيهات الذكية', hint: 'الرصيد والإنفاق والمواعيد', open: (c) => push(c, const AlertsScreen())));
  moduleLinks['/insights'] = (c, uri) async {
    final seg = uri.pathSegments.length >= 2 ? uri.pathSegments[1] : '';
    return push(c, switch (seg) {
      'forecast' => const AnalysisScreen(tab: 'forecast'),
      'health' => const AnalysisScreen(tab: 'health'),
      'alerts' => const AlertsScreen(),
      'recommendations' => const RecommendationsScreen(),
      _ => const AnalysisScreen(),
    });
  };

  registerParityModules();
  registerExtraModules();
}
