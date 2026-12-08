import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/api/cookie_store.dart';
import '../core/api/offline_cache.dart';
import '../data/auth/auth_repository.dart';
import '../data/dashboard/dashboard_repository.dart';
import '../data/notifications/notifications_repository.dart';
import '../data/onboarding/onboarding_repository.dart';
import '../data/associations/associations_repository.dart';
import '../data/associations/demo_associations.dart';
import '../data/cards/cards_repository.dart';
import '../data/cards/demo_cards.dart';
import '../data/installments/demo_installments.dart';
import '../data/installments/installments_repository.dart';
import '../data/recurring/recurring_repository.dart';
import '../data/search/search_repository.dart';
import '../data/settlements/demo_settlements.dart';
import '../data/settlements/settlements_repository.dart';
import '../data/transactions/demo_transactions.dart';
import '../data/transactions/transaction_models.dart';
import '../data/transactions/transaction_writes.dart';
import '../data/transactions/transactions_repository.dart';
import '../data/wallets/demo_wallets.dart';
import '../data/transactions/refunds.dart';
import '../data/wallets/consolidations.dart';
import '../data/wallets/payment_instruments.dart';
import '../data/wallets/wallets_repository.dart';
import '../data/calendar/calendar_repository.dart';
import '../data/planning/planning_repository.dart';
import '../data/reports/reports_repository.dart';
import '../data/salary/salary_repository.dart';
import '../data/insights/insights_repository.dart';
import '../data/investments/investments_repository.dart';
import '../data/wealth/wealth_repository.dart';
import '../data/parity_repos.dart';

/// Where the data comes from: `--dart-define=MALLY_DATA=api` (the server, the
/// default) or `=demo` (invented data, every screen says so). Never mixed:
/// one source for the whole app, chosen at launch.
enum DataSource {
  api,
  demo;

  static DataSource fromEnvironment() => const String.fromEnvironment('MALLY_DATA') == 'demo' ? DataSource.demo : DataSource.api;
}

/// The API's address: `--dart-define=MALLY_API=…`. Default: production
/// (https://mally-finance.com) in a release build; otherwise the laptop's
/// local API reached over USB (`adb reverse tcp:4000 tcp:4000`).
const _apiFromBuild = String.fromEnvironment('MALLY_API');
const apiBaseUrl = _apiFromBuild != '' ? _apiFromBuild : (kReleaseMode ? 'https://mally-finance.com' : 'http://127.0.0.1:4000');

/// Every repository the screens use, built once at launch.
class AppRepositories {
  AppRepositories({required this.auth, required this.dashboard, required this.transactions, required this.onboarding, required this.notifications, required this.wallets, required this.writes, required this.search, required this.settlements, required this.cards, required this.installments, required this.associations, required this.recurring, this.planning = const UnavailablePlanningRepository(), this.salary = const UnavailableSalaryRepository(), this.calendar = const UnavailableCalendarRepository(), this.reports = const UnavailableReportsRepository(), this.wealth = const UnavailableWealthRepository(), this.investments = const UnavailableInvestmentsRepository(), this.insights = const UnavailableInsightsRepository(), this.instruments = const UnavailableInstrumentsRepository(), this.consolidations = const UnavailableConsolidationsRepository(), this.refunds = const UnavailableRefundsRepository(), this.api, ParityRepos? parity}) : parity = parity ?? ParityRepos(api);

  /// The server, through one client (one cookie jar for every call).
  factory AppRepositories.api({Uri? baseUrl, CookiePersistence persistence = const SecureCookiePersistence(), OfflineStore? offline = const VaultOfflineStore()}) {
    final cookies = CookieStore(persistence);
    final api = ApiClient(baseUrl: baseUrl ?? Uri.parse(apiBaseUrl), cookies: cookies, offline: offline == null ? null : OfflineCache(offline));
    return AppRepositories(
      api: api,
      auth: ApiAuthRepository(api, cookies),
      dashboard: ApiDashboardRepository(api),
      transactions: ApiTransactionsRepository(api),
      onboarding: ApiOnboardingRepository(api),
      notifications: ApiNotificationsRepository(api),
      wallets: ApiWalletsRepository(api),
      writes: ApiTransactionWrites(api),
      search: ApiSearchRepository(api),
      settlements: ApiSettlementsRepository(api),
      cards: ApiCardsRepository(api),
      installments: ApiInstallmentsRepository(api),
      associations: ApiAssociationsRepository(api),
      recurring: ApiRecurringRepository(api),
      planning: ApiPlanningRepository(api),
      salary: ApiSalaryRepository(api),
      calendar: ApiCalendarRepository(api),
      reports: ApiReportsRepository(api),
      wealth: ApiWealthRepository(api),
      investments: ApiInvestmentsRepository(api),
      insights: ApiInsightsRepository(api),
      instruments: ApiInstrumentsRepository(api),
      consolidations: ApiConsolidationsRepository(api),
      refunds: ApiRefundsRepository(api),
    );
  }

  /// Invented data for design review: [scenario] picks figures, an empty account, or a failure.
  factory AppRepositories.demo({DemoScenario scenario = DemoScenario.data, Duration? latency, Duration? dashboardLatency}) {
    final transactions = latency == null ? DemoTransactionsRepository(scenario: scenario) : DemoTransactionsRepository(scenario: scenario, latency: latency);
    final wallets = DemoWalletsRepository(transactions);
    final instruments = DemoInstrumentsRepository(wallets: wallets.list, seed: scenario == DemoScenario.empty ? const [] : null);
    transactions.instruments = instruments.list;
    return AppRepositories(
      auth: DemoAuthRepository(),
      dashboard: dashboardLatency == null ? DemoDashboardRepository(scenario: scenario) : DemoDashboardRepository(scenario: scenario, latency: dashboardLatency),
      transactions: transactions,
      onboarding: DemoOnboardingRepository(),
      notifications: DemoNotificationsRepository(),
      wallets: wallets,
      instruments: instruments,
      writes: DemoTransactionWrites(
        transactions,
        instruments: instruments,
        refs: {
          TxKind.income: {for (final r in demoFilterOptions.incomeSources) r.id: (r.name, r.color)},
          TxKind.expense: {for (final r in demoFilterOptions.categories) r.id: (r.name, r.color)},
        },
      ),
      search: DemoSearchRepository(),
      settlements: DemoSettlementsRepository(),
      cards: DemoCardsRepository(),
      installments: DemoInstallmentsRepository(),
      associations: DemoAssociationsRepository(),
      recurring: DemoRecurringRepository(),
    );
  }

  final ApiClient? api;
  final AuthRepository auth;
  final DashboardRepository dashboard;
  final TransactionsRepository transactions;
  final OnboardingRepository onboarding;
  final NotificationsRepository notifications;
  final WalletsRepository wallets;
  final TransactionWrites writes;
  final SearchRepository search;
  final SettlementsRepository settlements;
  final CardsRepository cards;
  final InstallmentsRepository installments;
  final AssociationsRepository associations;
  final RecurringRepository recurring;

  /// P3 — planning and reports. The demo build has no invented figures for them: its screens say they need the server.
  final PlanningRepository planning;
  final SalaryRepository salary;
  final CalendarRepository calendar;
  final ReportsRepository reports;

  /// P4 — wealth and investments; P5 — financial intelligence. Server only, like P3.
  final WealthRepository wealth;
  final InvestmentsRepository investments;
  final InsightsRepository insights;

  /// Payment instruments (P1·S7): how each wallet's money is reached; no balance of their own.
  final InstrumentsRepository instruments;

  /// Merging a wallet into an account (P1·S9): the demo has none (an empty list; a preview says it isn't available).
  final ConsolidationsRepository consolidations;

  /// Refunds of an expense (P1·S11): the demo has none (the section stays hidden).
  final RefundsRepository refunds;

  /// The web parity modules (account & security, transfers, freelance, AI, imports, advanced investments…). Server only.
  final ParityRepos parity;

  bool get isDemo => api == null;

  /// Bumped after every confirmed save or delete: the screens showing money refresh themselves.
  final changes = ValueNotifier<int>(0);

  void changed() => changes.value++;
}
