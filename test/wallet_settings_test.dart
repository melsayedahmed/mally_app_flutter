import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/wallets/wallet_settings.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// «إعدادات المحفظة» on the wallet's page (the web's WalletSettingsCard): its settings at a glance, the transfer-fee
/// rule in words, the recurring schedules on it, and «تعديل».
void main() {
  Wallet wallet({WalletFeeRule fee = const WalletFeeRule(), bool card = false}) => Wallet(
        id: 1,
        name: 'كاش',
        type: WalletType.cash,
        currency: 'EGP',
        status: 'active',
        color: 0xFF7C3AED,
        balance: Money.parse('1000'),
        openingBalance: Money.zero,
        openingDate: DateTime(2026, 1, 1),
        notes: 'للمصاريف اليومية',
        isSavings: true,
        isCreditCard: card,
        fee: fee,
      );

  Future<void> host(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: demoRepos(transactionsLatency: Duration.zero),
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    ));
  }

  testWidgets('its settings, the fee rule in words, the schedules on it, and «تعديل»', (tester) async {
    var edits = 0;
    const fee = WalletFeeRule(enabled: true, method: 'percentage', percent: '1.50', min: '5.00', payer: 'source');
    await host(tester, WalletSettingsSection(wallet: wallet(fee: fee), onEdit: () => edits++));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('إعدادات المحفظة'), findsOneWidget);
    expect(find.text('نعم'), findsOneWidget); // savings
    expect(find.text('للمصاريف اليومية'), findsOneWidget);
    expect(find.textContaining('1.5% من المبلغ'), findsOneWidget);
    expect(find.textContaining('تُخصم من هذه المحفظة فوق المبلغ'), findsOneWidget);
    expect(find.textContaining('إنترنت البيت'), findsOneWidget);
    expect(find.textContaining('تحويل للادخار'), findsOneWidget);
    await tester.tap(find.text('تعديل'));
    expect(edits, 1);
  });

  testWidgets('no fee says so; a credit card is managed from its card (no «تعديل» here)', (tester) async {
    await host(tester, WalletSettingsSection(wallet: wallet(card: true), onEdit: null));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('من صفحة البطاقة'), findsOneWidget);
    expect(find.text('تعديل'), findsNothing);
    await host(tester, WalletSettingsSection(wallet: wallet(), onEdit: () {}));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('بدون رسوم'), findsOneWidget);
  });
}
