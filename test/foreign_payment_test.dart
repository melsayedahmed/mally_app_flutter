import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';
import 'package:mally/features/transactions/tx_form_screen.dart';
import 'package:mally/features/transactions/widgets/foreign_payment.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'parity_fakes.dart';

/// «الشراء كان بعملة تانية» (server 0142): the conversion the form shows is the API's (half-up to the piastre), and
/// the draft sends what was paid with the wallet's amount; an edit that takes it off sends null.
void main() {
  test('a purchase in another currency, in the wallet’s: multiplied by the pair’s rate, half-up', () {
    expect(convertForeign('20', 'USD', 'EGP', '54'), Money.parse('1080.00'));
    expect(convertForeign('22.80', 'USD', 'EGP', '54.125'), Money.parse('1234.05'));
    // An EGP purchase on a USD card: the USD/EGP rate divides.
    expect(convertForeign('1080', 'EGP', 'USD', '54'), Money.parse('20.00'));
    expect(convertForeign('20', 'USD', 'EGP', ''), isNull);
    expect(convertForeign('0', 'USD', 'EGP', '54'), isNull);
    expect(convertForeign('20', 'EGP', 'EGP', '1'), isNull);
  });

  test('the draft sends it with the wallet’s amount; dropping it sends null', () {
    Map<String, Object?> base(ForeignPay? f, {bool drop = false}) =>
        TxDraft(kind: TxKind.expense, date: DateTime(2026, 12, 13), amount: '1080.00', walletId: 1, refId: 2, foreign: f, dropForeign: drop).toJson(forEdit: true);
    expect(base(const ForeignPay(amount: '20', currency: 'USD', rate: '54'))['foreign'], {'amount': '20', 'currency': 'USD', 'rate': '54'});
    expect(base(null, drop: true).containsKey('foreign'), isTrue);
    expect(base(null, drop: true)['foreign'], isNull);
    expect(base(null).containsKey('foreign'), isFalse);
  });

  Json rate(String base, String quote, String day, String value) =>
      {'id': day.hashCode, 'baseCurrency': base, 'quoteCurrency': quote, 'effectiveDate': day, 'buyRate': value, 'sellRate': value, 'midRate': value, 'auto': true, 'usageCount': 0};
  final rates = [rate('USD', 'EGP', '2026-12-23', '53.82674'), rate('USD', 'EGP', '2026-12-24', '53.9'), rate('EUR', 'EGP', '2026-12-23', '57.6')];

  test('the rate starts from the saved one in effect on the purchase’s day', () {
    expect(savedRateFor(rates, 'USD', 'EGP', DateTime(2026, 12, 23, 15, 58)), '53.82674');
    expect(savedRateFor(rates, 'USD', 'EGP', DateTime(2026, 12, 25)), '53.9');
    expect(savedRateFor(rates, 'EUR', 'EGP', DateTime(2026, 12, 30)), '57.6');
    expect(savedRateFor(rates, 'GBP', 'EGP', DateTime(2026, 12, 23)), '');
    expect(savedRateFor(rates, 'EGP', 'EGP', DateTime(2026, 12, 23)), '');
  });

  test('a purchase from before the first rate (the automatic ones start the day they were first fetched): the oldest after it', () {
    expect(savedRateFor(rates, 'USD', 'EGP', DateTime(2026, 12, 13)), '53.82674');
    expect(convertForeign('22.80', 'USD', 'EGP', savedRateFor(rates, 'USD', 'EGP', DateTime(2026, 12, 13))), Money.parse('1227.25'));
  });

  testWidgets('a bank message from an earlier day in dollars: the form opens with the rate filled in', (tester) async {
    final f = ParityTestRepos();
    f.api.route('/currencies', 'x_currencies');
    // The automatic rates began today; the purchase was ten days ago.
    final today = DateTime.now();
    f.api.routes['GET /exchange-rates'] = (_, _) => [rate('USD', 'EGP', isoDay(today), '53.82674')];
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: f.repos,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: TxFormScreen(prefill: TxPrefill(amount: '22.80', date: today.subtract(const Duration(days: 10)), walletId: 2, currency: 'USD')),
        ),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final field = tester.widgetList<MallyTextField>(find.byType(MallyTextField)).firstWhere((w) => w.label.startsWith('سعر الصرف'));
    expect(field.label, 'سعر الصرف (USD/EGP)');
    expect(field.controller.text, '53.82674');
    expect(find.textContaining('1,227.25'), findsOneWidget);
  });
}
