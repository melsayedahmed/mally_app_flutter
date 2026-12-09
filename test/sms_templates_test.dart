import 'package:flutter_test/flutter_test.dart';
import 'package:mally/data/sms/bank_sms_parser.dart';
import 'package:mally/data/sms/bank_sms_service.dart';
import 'package:mally/data/sms/sms_templates.dart';
import 'package:mally_sms/mally_sms.dart';

/// Bank message templates on the phone (P2), the same cases as the server's packages/shared/test/sms-templates.test.ts:
/// a template taught by the administrator reads messages written that way, whatever their numbers, digits and
/// spacing, and nothing written another way. Every message here is invented.
void main() {
  const nbe = 'تم خصم مبلغ {amount} جنيه من بطاقتكم رقم ****{card} لدى {merchant} في {#}/{#}/{#} الساعة {#}:{#}. الرصيد المتاح {#} جنيه';
  const cib = 'Your card ending {card} was charged EGP {amount} at {merchant}';

  group('reading by a template (as the server)', () {
    test('another message written the same way, whatever its numbers, digits and spacing', () {
      expect(matchSmsTemplate(nbe, 'تم خصم مبلغ 75 جنيه من بطاقتكم رقم ****1234 لدى صيدلية الحي في 9/1/2027 الساعة 9:30. الرصيد المتاح 120.5 جنيه'), (amount: '75', card: '1234', merchant: 'صيدلية الحي'));
      expect(matchSmsTemplate(nbe, 'تم  خصم مبلغ ١٢٠٫٥٠ جنيه من بطاقتكم رقم ****٤٨٢١ لدى اوبر في ٠١/٠١/٢٠٢٧ الساعة ١٠:٠٠.  الرصيد المتاح ١٬٠٠٠ جنيه'), (amount: '120.50', card: '4821', merchant: 'اوبر'));
    });

    test('never a message written another way', () {
      expect(matchSmsTemplate(nbe, 'تم إيداع مبلغ 75 جنيه في حسابكم'), isNull);
      expect(matchSmsTemplate(nbe, 'كود التحقق 123456'), isNull);
    });

    test('English, the shop last; the first matching template of the message’s sender', () {
      expect(matchSmsTemplate(cib, 'your card ending 9999 was charged EGP 1,000 at TALABAT EGYPT'), (amount: '1000', card: '9999', merchant: 'TALABAT EGYPT'));
      const rules = [
        SmsTemplateRule(id: 1, sender: 'CIB', direction: 'debit', currency: 'EGP', template: cib),
        SmsTemplateRule(id: 2, sender: 'NBE', direction: 'debit', currency: 'EGP', template: nbe),
      ];
      final r = readWithTemplates(rules, 'Your card ending 9999 was charged EGP 5 at X', sender: 'C.I.B')!;
      expect((r.rule.id, r.read.amount, r.read.card, r.read.merchant), (1, '5', '9999', 'X'));
    });

    test('normalises Arabic digits, marks and spaces; case-insensitive', () {
      expect(normalizeSms(' ١٬٢٥٠٫٥٠   جنيه '), '1,250.50 جنيه');
      expect(compileSmsTemplate('Paid {amount} EGP').hasMatch('PAID 5 egp'), isTrue);
    });
  });

  group('on the phone', () {
    PhoneSms sms(int id, String body, {String sender = 'BankX', DateTime? at}) => (id: id, sender: sender, body: body, date: at ?? DateTime(2026, 12, 8, 9));

    test('a taught format reads a bank the general reading can’t; its direction and currency are the template’s', () {
      const rules = [SmsTemplateRule(id: 3, sender: 'BankX', direction: 'credit', currency: 'USD', template: 'Mablagh {amount} wasal le-karto {card}')];
      final message = sms(1, 'Mablagh 40.25 wasal le-karto 7788');
      expect(parseBankSms(id: 1, sender: 'BankX', body: message.body, date: message.date), isNull);
      final t = readSms(message, rules)!;
      expect((t.direction, t.amount, t.currency, t.lastFour), (SmsDirection.credit, '40.25', 'USD', '7788'));
      // Without a template that reads it: the general reading.
      expect(readSms(sms(2, 'تم خصم 99 جنيه لدى صيدلية'), rules)!.amount, '99');
    });

    test('the templates are downloaded on each look, their senders read too, kept for a look without the internet', () async {
      final source = _Source([sms(1, 'Mablagh 40.25 wasal le-karto 7788')]);
      final store = MemorySmsStateStore();
      var online = true;
      final service = BankSms(source: source, store: store, clock: () => DateTime(2026, 12, 8, 12))
        ..templatesSource = () async {
          if (!online) throw Exception('offline');
          return const [SmsTemplateRule(id: 3, sender: 'BankX', direction: 'debit', currency: 'EGP', template: 'Mablagh {amount} wasal le-karto {card}')];
        };
      await service.enable();
      expect(source.senders, contains('BankX'));
      expect(service.pending.value.single.amount, '40.25');
      // Offline next time (another launch): the kept templates still read.
      online = false;
      source.messages = [sms(2, 'Mablagh 10 wasal le-karto 1111', at: DateTime(2026, 12, 8, 12, 30))];
      final again = BankSms(source: source, store: store, clock: () => DateTime(2026, 12, 8, 13))..templatesSource = () async => throw Exception('offline');
      await again.scan();
      expect(again.pending.value.map((p) => p.amount), ['40.25', '10']);
    });
  });
}

class _Source implements SmsSource {
  _Source(this.messages);

  List<PhoneSms> messages;
  List<String> senders = const [];

  @override
  Future<bool> supported() async => true;
  @override
  Future<bool> granted() async => true;
  @override
  Future<bool> request() async => true;
  @override
  Future<List<PhoneSms>> inbox({required DateTime since, required List<String> senders}) async {
    this.senders = senders;
    return [for (final m in messages) if (m.date.isAfter(since)) m];
  }

  @override
  Future<bool> listening() async => true;
  @override
  Future<void> configure({required bool enabled, required List<String> senders, required Map<String, String> words}) async {}
}
