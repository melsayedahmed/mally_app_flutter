import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/features/extras/clouds_screens.dart';

/// Where a savings cloud's money can come from or go to (P1·S2): every active wallet but a credit card's
/// ledger, recognised by its card link (`isCreditCard` in /wallets) — never by the wallet type. A wallet of type
/// "card" with no credit card is an ordinary wallet (as on the server and the web since S1).
void main() {
  Json wallet(int id, String name, String type, {bool? isCreditCard, String status = 'active', String balance = '0.00'}) => {
        'id': id,
        'name': name,
        'type': type,
        'status': status,
        'balance': {'balance': balance},
        'isCreditCard': ?isCreditCard,
      };

  final wallets = [
    wallet(1, 'كاش', 'cash', isCreditCard: false, balance: '500.00'),
    wallet(2, 'بطاقة قديمة', 'card', isCreditCard: false, balance: '180.00'),
    wallet(3, 'فيزا', 'card', isCreditCard: true, balance: '-1500.00'),
    wallet(4, 'محفظة مؤرشفة', 'e_wallet', isCreditCard: false, status: 'archived'),
  ];

  test('a wallet of type "card" without a credit card is offered like any wallet, with its balance', () {
    final choices = cloudFundingWallets(wallets);
    expect(choices, contains((2, 'بطاقة قديمة', '180.00')));
  });

  test('a real credit card is never offered (its card link), nor an inactive wallet', () {
    final ids = cloudFundingWallets(wallets).map((w) => w.$1).toList();
    expect(ids, [1, 2]);
    expect(ids, isNot(contains(3)));
    expect(ids, isNot(contains(4)));
  });

  test('the wallet type alone decides nothing: a "card" wallet is kept or dropped only by isCreditCard', () {
    final ids = cloudFundingWallets([
      wallet(5, 'أ', 'card', isCreditCard: false),
      wallet(6, 'ب', 'card', isCreditCard: true),
      wallet(7, 'ج', 'bank', isCreditCard: false),
    ]).map((w) => w.$1);
    expect(ids, [5, 7]);
  });
}
