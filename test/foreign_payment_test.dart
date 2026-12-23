import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/transactions/transaction_writes.dart';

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
}
