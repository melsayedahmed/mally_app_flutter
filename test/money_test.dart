import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';

void main() {
  group('Money', () {
    test('keeps decimal strings exact (no floating point)', () {
      expect((Money.parse('0.1') + Money.parse('0.2')), Money.parse('0.3'));
      expect((Money.parse('22500.00') - Money.parse('14830.40')).toString(), '7669.6');
    });

    test('formats like the web: two decimals, grouped, Latin digits, no sign', () {
      expect(Money.parse('48250.75').formatAbs(), '48,250.75');
      expect(Money.parse('-1250').formatAbs(), '1,250.00');
      expect(Money.parse('0.005').formatAbs(), '0.01');
      expect(Money.parse('999999.995').formatAbs(), '1,000,000.00');
      expect(Money.parse('100').formatAbs(), '100.00');
    });

    test('shareOf is for bar widths and is safe on zero', () {
      expect(Money.parse('50').shareOf(Money.parse('200')), 0.25);
      expect(Money.parse('50').shareOf(Money.zero), 0);
    });
  });

  group('sign-in validation (web loginSchema)', () {
    test('requires a valid email and a password', () {
      expect(validateSignIn(email: '', password: ''), {'email': 'هذا الحقل مطلوب', 'password': 'هذا الحقل مطلوب'});
      expect(validateSignIn(email: 'not-an-email', password: 'x'), {'email': 'أدخل بريداً إلكترونياً صحيحاً'});
      expect(validateSignIn(email: ' user@example.com ', password: 'x'), isEmpty);
    });
  });
}
