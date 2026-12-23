import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/transactions/tx_form_screen.dart' show FormKind, payFromAccounts;
import 'package:mally/features/wallets/wallet_card.dart';
import 'package:material_ui/material_ui.dart';

/// One «دفعت من» list (after P1·S12), as the web: each wallet, then the cards / apps that reach its money — tapping
/// the card chooses its wallet with it; the balance changes in the wallet only. A wallet's card names its payment
/// methods. Illustrative data.
void main() {
  Wallet wallet(int id, String name, {bool isCreditCard = false, String status = 'active'}) => Wallet(
        id: id,
        name: name,
        type: WalletType.eWallet,
        currency: 'EGP',
        status: status,
        color: 0xFF2563EB,
        balance: Money.parse('1000'),
        openingBalance: Money.zero,
        openingDate: DateTime(2026),
        isCreditCard: isCreditCard,
      );
  PaymentInstrument instrument(int id, int walletId, String name, {String status = 'active', String? lastFour}) =>
      PaymentInstrument(id: id, walletId: walletId, walletName: '', kind: InstrumentKind.debitCard, name: name, status: status, lastFour: lastFour);

  final cash = wallet(1, 'كاش');
  final instapay = wallet(2, 'InstaPay');
  final visa = wallet(3, 'فيزا', isCreditCard: true);
  final list = [instrument(7, 2, 'البنك الأهلي', lastFour: '4821'), instrument(8, 2, 'كارت قديم', status: 'archived'), instrument(9, 3, 'لا يظهر')];

  test('each wallet, then its active cards / apps; never on a credit card, never an archived one', () {
    final choices = payFromChoices([cash, instapay, visa], list);
    expect(choices.map((c) => (c.wallet.id, c.instrument?.id)), [(1, null), (2, null), (2, 7), (3, null)]);
  });

  test('without instruments, the wallets exactly as before; an edit keeps its own card on its wallet', () {
    expect(payFromChoices([cash, instapay], const []).map((c) => c.instrument), [null, null]);
    expect(payFromChoices([instapay], list, keepId: (w) => w == 2 ? 8 : null).map((c) => c.instrument?.id), [null, 8, 7]);
  });

  testWidgets('a wallet’s card names its payment methods; none without any', (tester) async {
    Future<void> show(List<String> instruments) => tester.pumpWidget(SettingsScope(
          settings: AppSettings(),
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: WalletCard(wallet: instapay, trend: null, trendsLoading: false, onTap: () {}, instruments: instruments)),
          ),
        ));
    await show([instrumentLabel(list.first)]);
    expect(find.text('البنك الأهلي •••• 4821'), findsOneWidget);
    await show(const []);
    expect(find.textContaining('البنك الأهلي'), findsNothing);
  });

  test('an expense can be paid with a credit card (after the wallets, as on the website); income and transfers never offer one', () {
    final shown = [visa, cash, instapay];
    expect(payFromAccounts(shown, FormKind.expense).map((w) => w.id), [1, 2, 3]);
    expect(payFromAccounts(shown, FormKind.income).map((w) => w.id), [1, 2]);
    expect(payFromAccounts(shown, FormKind.transfer).map((w) => w.id), [1, 2]);
    // A record already on the card keeps it shown.
    expect(payFromAccounts(shown, FormKind.income, keep: 3).map((w) => w.id), [1, 2, 3]);
    // The card has no payment methods of its own: it is one choice in «دفعت من».
    expect(payFromChoices(payFromAccounts(shown, FormKind.expense), list).map((c) => (c.wallet.id, c.instrument?.id)), [(1, null), (2, null), (2, 7), (3, null)]);
  });
}
