import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/period/period.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/transaction_writes.dart' show DemoMonthSource;
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/wallets/demo_wallets.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/wallets/wallet_detail_screen.dart';
import 'package:material_ui/material_ui.dart';

/// A month of [count] expenses of 10 each on wallet 1.
class _BusyWallets extends DemoWalletsRepository {
  _BusyWallets(super.months, this.count);

  final int count;

  @override
  Future<WalletStatement> statement(int id, {required int year, required int month}) async {
    final wallet = (await list()).firstWhere((w) => w.id == id);
    var balance = Money.parse('1000');
    final lines = [
      for (var i = 1; i <= count; i++)
        StatementLine(
          movement: LedgerMovement(kind: MovementKind.expense, sourceId: i, walletId: id, walletName: wallet.name, currency: 'EGP', date: DateTime(year, month, 1 + i % 28), amount: Money.parse('10'), description: 'حركة $i', createdAt: DateTime(year, month, 1)),
          signedAmount: Money.parse('-10'),
          balanceAfter: balance = balance - Money.parse('10'),
        ),
    ];
    return WalletStatement(wallet: wallet, carriedForward: Money.parse('1000'), lines: lines, inflow: Money.zero, outflow: Money.parse('${10 * count}'), closingBalance: balance);
  }
}

void main() {
  Future<void> open(WidgetTester tester, int count) async {
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final demo = AppRepositories.demo(latency: Duration.zero, dashboardLatency: Duration.zero);
    final busy = _BusyWallets(demo.transactions as DemoMonthSource, count);
    final repos = AppRepositories(
      auth: demo.auth,
      dashboard: demo.dashboard,
      transactions: demo.transactions,
      onboarding: demo.onboarding,
      notifications: demo.notifications,
      wallets: busy,
      writes: demo.writes,
      search: demo.search,
      settlements: demo.settlements,
      cards: demo.cards,
      installments: demo.installments,
      associations: demo.associations,
      recurring: demo.recurring,
      instruments: demo.instruments,
    );
    final wallet = (await tester.runAsync(busy.list))!.first;
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: repos,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: WalletDetailScreen(wallet: wallet, period: SelectedPeriod()),
        ),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Finder text(String t) => find.text(t, skipOffstage: false);
  Finder row(int n) => find.textContaining(RegExp('حركة $n\$'), skipOffstage: false);

  Future<void> tapMore(WidgetTester tester, String label) async {
    await tester.ensureVisible(text(label));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(text(label));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a long month: 25 movements, then «عرض المزيد» a page at a time', (tester) async {
    await open(tester, 60);
    expect(text('25 من 60 حركة'), findsOneWidget);
    await tester.ensureVisible(text('25 من 60 حركة'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(row(36), findsOneWidget, reason: 'newest first: 60 down to 36');
    expect(row(35), findsNothing);
    await tapMore(tester, 'عرض المزيد (25)');
    expect(text('50 من 60 حركة'), findsOneWidget);
    await tapMore(tester, 'عرض المزيد (10)');
    expect(text('60 من 60 حركة'), findsOneWidget);
    expect(find.textContaining('عرض المزيد', skipOffstage: false), findsNothing);
    await tester.ensureVisible(text('60 من 60 حركة'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(row(1), findsOneWidget);
  });

  testWidgets('a short month shows everything, no pager', (tester) async {
    await open(tester, 12);
    expect(row(12), findsOneWidget);
    expect(find.textContaining('من 12 حركة', skipOffstage: false), findsNothing);
    expect(find.textContaining('عرض المزيد', skipOffstage: false), findsNothing);
  });
}
