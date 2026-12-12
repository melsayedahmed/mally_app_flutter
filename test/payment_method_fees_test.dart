import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/associations/associations_repository.dart';
import 'package:mally/data/associations/demo_associations.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/associations/association_forms.dart';
import 'package:mally/features/wallets/instruments.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// A payment method's own fee (server 0136): InstaPay's fee on a bank account whose other payments cost nothing. The
/// form keeps the rule, it is sent only when used (a server before 0136 refuses the fields), and an association
/// installment can be paid with a method — its fee switch then names the method.
class _PayRecorder extends DemoAssociationsRepository {
  final calls = <({int walletId, bool applyFee, int? instrumentId})>[];

  @override
  Future<Association> pay(int id, {required DateTime date, required int walletId, bool applyFee = true, int? instrumentId, required String requestId}) async {
    calls.add((walletId: walletId, applyFee: applyFee, instrumentId: instrumentId));
    return get(id);
  }
}

void main() {
  const instapay = WalletFeeRule(enabled: true, method: 'percentage', percent: '0.1000', min: '0.50', max: '20.00');

  test('read from the server, and sent only when used', () {
    final i = PaymentInstrument.fromJson({'id': 1, 'walletId': 2, 'walletName': 'البنك', 'kind': 'instapay', 'name': 'إنستاباي', ...instapay.toJson()});
    expect((i.fee.enabled, i.fee.method, i.fee.percent, i.fee.max), (true, 'percentage', '0.1000', '20.00'));
    expect(PaymentInstrument.fromJson({'id': 1, 'walletId': 2, 'kind': 'other', 'name': 'x'}).fee.enabled, isFalse, reason: 'a server before 0136');
    const plain = InstrumentInput(walletId: 2, kind: InstrumentKind.instapay, name: 'x');
    expect(plain.toJson().keys.where((k) => k.startsWith('transferFee')), isEmpty);
    expect(const InstrumentInput(walletId: 2, kind: InstrumentKind.instapay, name: 'x', fee: instapay).toJson(), containsPair('transferFeePercent', '0.1000'));
  });

  Future<AppRepositories> host(WidgetTester tester, Widget Function(BuildContext) page, {_PayRecorder? associations}) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final d = demoRepos(transactionsLatency: Duration.zero);
    final repos = AppRepositories(
      auth: d.auth,
      dashboard: d.dashboard,
      transactions: d.transactions,
      onboarding: d.onboarding,
      notifications: d.notifications,
      wallets: d.wallets,
      writes: d.writes,
      search: d.search,
      settlements: d.settlements,
      cards: d.cards,
      installments: d.installments,
      associations: associations ?? d.associations,
      recurring: d.recurring,
      instruments: d.instruments,
    );
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: Repos(
        repositories: repos,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<String>(builder: page)), child: const Text('افتح'))))),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    return repos;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('a payment method form: its own fee turned on, a percentage with a maximum', (tester) async {
    final bank = (await tester.runAsync(() => demoRepos(transactionsLatency: Duration.zero).wallets.list()))!.firstWhere((w) => w.id == 2);
    final repos = await host(tester, (_) => InstrumentFormScreen(wallet: bank));
    await tester.tap(find.text('إنستاباي').first);
    await tester.enterText(find.byType(TextField).at(0), 'إنستاباي البنك');
    await tester.ensureVisible(find.text('رسوم وسيلة الدفع'));
    await tester.tap(find.text('رسوم وسيلة الدفع'));
    await settle(tester);
    await tester.tap(find.text('إضافة').last);
    await settle(tester);
    expect(find.text('هذا الحقل مطلوب'), findsOneWidget, reason: 'the percentage is missing');
    final percent = find.widgetWithText(TextField, '0.1');
    await tester.ensureVisible(percent);
    await tester.enterText(percent, '0.1');
    await tester.tap(find.text('إضافة').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await settle(tester);
    final made = (await tester.runAsync(repos.instruments.list))!.firstWhere((i) => i.name == 'إنستاباي البنك');
    expect((made.fee.enabled, made.fee.method, made.fee.percent), (true, 'percentage', '0.1'));
  });

  testWidgets('an association installment paid with InstaPay: the fee switch names it, and the method is sent', (tester) async {
    final recorder = _PayRecorder();
    final a = (await tester.runAsync(() => recorder.get(1)))!;
    final repos = await host(tester, (context) => TextButton(onPressed: () => openAssociationPay(context, a), child: const Text('ادفع')), associations: recorder);
    await tester.runAsync(() => repos.instruments.create(const InstrumentInput(walletId: 2, kind: InstrumentKind.instapay, name: 'إنستاباي', fee: instapay)));
    await tester.tap(find.text('ادفع'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await settle(tester);
    expect(find.text('وسيلة الدفع'), findsNothing, reason: 'the demo cash wallet has no payment methods');
    await tester.tap(find.text('البنك'));
    await settle(tester);
    expect(find.text('وسيلة الدفع'), findsOneWidget);
    expect(find.text('تطبيق رسوم العملية'), findsNothing, reason: 'the bank itself has no fee');
    await tester.tap(find.text('إنستاباي').last);
    await settle(tester);
    expect(find.textContaining('تُحسب رسوم «إنستاباي»'), findsOneWidget);
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    final call = recorder.calls.single;
    expect((call.walletId, call.applyFee), (2, true));
    expect(call.instrumentId, isNotNull);
  });
}
