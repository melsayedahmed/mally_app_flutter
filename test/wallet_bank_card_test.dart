import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/features/wallets/wallet_form_screen.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// A new bank account: its bank's name and its card — the last 4 digits, or the whole number of which only the last
/// 4 are kept — become a debit card among its payment methods. The whole number is never sent.
void main() {
  test('the card: the last 4 digits, or the whole number (spaces, dashes, Arabic digits) read for them', () {
    expect(cardLastFour(''), '');
    expect(cardLastFour('4821'), '4821');
    expect(cardLastFour('4111 1111 1111 1234'), '1234');
    expect(cardLastFour('5078-0300-1234-5678'), '5678');
    expect(cardLastFour('٤٨٢١'), '4821');
    expect(cardLastFour('482'), isNull);
    expect(cardLastFour('12345'), isNull);
    expect(cardLastFour('48a1'), isNull);
  });

  testWidgets('«حساب بنكي»: the bank and the card become the account’s debit card; the whole number never leaves', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final AppRepositories repos = demoRepos(transactionsLatency: Duration.zero);
    String? done;
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: repos,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(builder: (context) => Scaffold(body: TextButton(onPressed: () async => done = await openWalletForm(context), child: const Text('open')))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('اسم البنك (اختياري)'), findsNothing, reason: 'cash by default');
    await tester.enterText(find.byType(TextField).first, 'حساب الراتب');
    await tester.tap(find.text('حساب بنكي'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(MallyTextField)), matching: find.byType(TextField));
    final bank = field('اسم البنك (اختياري)');
    final card = field('رقم الكارت (اختياري)');
    await tester.enterText(bank, 'البنك الأهلي');
    await tester.enterText(card, '123');
    await tester.ensureVisible(find.byType(PrimaryButton).last);
    await tester.tap(find.byType(PrimaryButton).last);
    await tester.pumpAndSettle();
    expect(find.text('اكتب آخر 4 أرقام من الكارت أو رقمه كله'), findsOneWidget);
    await tester.enterText(card, '4111 1111 1111 1234');
    await tester.ensureVisible(find.byType(PrimaryButton).last);
    await tester.tap(find.byType(PrimaryButton).last);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(done, 'تمت إضافة المحفظة');
    final cards = (await tester.runAsync(() => repos.instruments.list()))!.where((i) => i.name == 'كارت البنك الأهلي').toList();
    expect(cards, hasLength(1));
    expect((cards.single.kind, cards.single.provider, cards.single.lastFour), (InstrumentKind.debitCard, 'البنك الأهلي', '1234'));
  });
}
