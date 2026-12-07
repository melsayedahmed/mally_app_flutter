import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

/// The opening-balance rule on the phone (P1·S3), the same as the server's (shared openingBalanceProblem): below
/// zero only for a credit card's ledger — its card link, never the wallet type. A wallet kept from before the rule
/// (type «بطاقة», no credit card, negative opening balance) keeps its own value: zero or more, never another negative.
void main() {
  Money m(String v) => Money.parse(v);
  Wallet wallet({required WalletType type, required String opening, bool isCreditCard = false}) => Wallet(
        id: 1,
        name: 'محفظة',
        type: type,
        currency: 'EGP',
        status: 'active',
        color: 0xFF0F766E,
        balance: Money.zero,
        openingBalance: m(opening),
        openingDate: DateTime(2026),
        isCreditCard: isCreditCard,
      );

  group('openingBalanceProblem', () {
    test('zero or more is always fine', () {
      for (final v in ['0', '0.00', '15000.50']) {
        expect(openingBalanceProblem(openingBalance: m(v), type: WalletType.cash, isCreditCard: false), isNull);
      }
    });

    test('a new wallet below zero is refused whatever its type — «بطاقة» included', () {
      for (final t in WalletType.values) {
        expect(openingBalanceProblem(openingBalance: m('-0.01'), type: t, isCreditCard: false), 'negative', reason: t.api);
      }
    });

    test('a credit card’s ledger may be below zero, and change to another negative value', () {
      expect(openingBalanceProblem(openingBalance: m('-900'), type: WalletType.card, isCreditCard: true, previous: m('-700')), isNull);
    });

    test('a wallet kept from before the rule keeps its own negative value, never another, never another type', () {
      final previous = m('-20.00');
      expect(openingBalanceProblem(openingBalance: m('-20'), type: WalletType.card, isCreditCard: false, previous: previous), isNull);
      expect(openingBalanceProblem(openingBalance: m('-30'), type: WalletType.card, isCreditCard: false, previous: previous), 'negative');
      expect(openingBalanceProblem(openingBalance: m('0'), type: WalletType.card, isCreditCard: false, previous: previous), isNull);
      expect(openingBalanceProblem(openingBalance: m('-20'), type: WalletType.cash, isCreditCard: false, previous: previous), 'type_change');
      expect(openingBalanceProblem(openingBalance: m('-20'), type: WalletType.card, isCreditCard: false, previous: m('0')), 'negative');
    });
  });

  group('the wallet form', () {
    test('offers «بطاقة» only to a wallet that already has it (a new one never)', () {
      expect(walletTypeChoices(null), isNot(contains(WalletType.card)));
      expect(walletTypeChoices(wallet(type: WalletType.cash, opening: '0')), isNot(contains(WalletType.card)));
      expect(walletTypeChoices(wallet(type: WalletType.card, opening: '-20')), contains(WalletType.card));
    });

    test('offers a negative opening balance only to a credit card or a wallet that already has one', () {
      expect(offersNegativeOpening(null), isFalse);
      expect(offersNegativeOpening(wallet(type: WalletType.cash, opening: '100')), isFalse);
      expect(offersNegativeOpening(wallet(type: WalletType.card, opening: '50')), isFalse);
      expect(offersNegativeOpening(wallet(type: WalletType.card, opening: '-20')), isTrue);
      expect(offersNegativeOpening(wallet(type: WalletType.card, opening: '-700', isCreditCard: true)), isTrue);
    });
  });
}
