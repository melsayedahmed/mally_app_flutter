import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/refunds.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/wallets/consolidations.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/transactions/widgets/refunds_section.dart';
import 'package:mally/features/wallets/consolidation.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// The demo (P1·S12): merging wallets and refunds have no server, so they say «غير متاح في وضع التجربة» plainly,
/// offer nothing to press, and never pretend to have done anything.
void main() {
  Future<AppRepositories> host(WidgetTester tester, Widget Function(AppRepositories repos) child) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repos = demoRepos(transactionsLatency: Duration.zero);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: repos,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: SingleChildScrollView(child: child(repos))),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    return repos;
  }

  test('the demo’s merges and refunds refuse every write, nothing recorded', () async {
    final repos = demoRepos(transactionsLatency: Duration.zero);
    expect(repos.consolidations, isA<UnavailableConsolidationsRepository>());
    expect(repos.refunds, isA<UnavailableRefundsRepository>());
    expect(await repos.consolidations.list(), isEmpty);
    final request = ConsolidationRequest(sourceWalletId: 1, targetWalletId: 2, date: DateTime(2026, 12, 8), transferAmount: '0', adjustmentAmount: '0', instrumentKind: 'debit_card');
    await expectLater(repos.consolidations.preview(request), throwsA(isA<WriteFailure>().having((e) => e.message, 'message', 'هذه الخاصية غير متاحة حالياً')));
    await expectLater(repos.consolidations.confirm(request, previewHash: 'x', requestId: ApiClient.requestId()), throwsA(isA<WriteFailure>()));
    await expectLater(repos.refunds.create(1, RefundInput(walletId: 1, date: DateTime(2026, 12, 8), amount: '1'), requestId: 'r'), throwsA(isA<WriteFailure>()));
    expect(await repos.consolidations.list(), isEmpty);
  });

  testWidgets('a wallet: «دمج المحافظ غير متاح في وضع التجربة», no merge button', (tester) async {
    late Wallet w;
    final repos = demoRepos(transactionsLatency: Duration.zero);
    w = (await tester.runAsync(() => repos.wallets.list()))!.firstWhere((x) => x.isActive && !x.isCreditCard);
    await host(tester, (_) => WalletConsolidationsSection(wallet: w));
    expect(find.text('دمج المحافظ غير متاح في وضع التجربة'), findsOneWidget);
    expect(find.text('دمج في حساب'), findsNothing);
  });

  testWidgets('an expense: «الاسترداد غير متاح في وضع التجربة», no refund button', (tester) async {
    final repos = demoRepos(transactionsLatency: Duration.zero);
    final now = DateTime.now();
    final page = (await tester.runAsync(() => repos.transactions.fetchPage(TxQuery(kind: TxKind.expense, year: now.year, month: now.month))))!;
    await host(tester, (_) => ExpenseRefundsSection(record: page.items.first));
    expect(find.text('الاسترداد غير متاح في وضع التجربة'), findsOneWidget);
    expect(find.text('تسجيل استرداد'), findsNothing);
  });
}
