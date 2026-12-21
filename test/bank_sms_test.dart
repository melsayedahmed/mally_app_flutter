import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/sms/bank_sms_parser.dart';
import 'package:mally/data/sms/bank_sms_service.dart';
import 'package:mally/data/transactions/demo_transactions.dart' show demoFilterOptions;
import 'package:mally/data/transactions/transaction_models.dart';
import 'package:mally/data/wallets/payment_instruments.dart';
import 'package:mally/features/sms/bank_sms_screen.dart';
import 'package:mally/ui/widgets/choices.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:mally_sms/mally_sms.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// «رسائل البنك» (P2): a bank's SMS read on the phone into a record to suggest — never recorded until the user saves
/// it, never suggested twice, off until turned on, nothing read without the phone's permission, everything forgotten
/// on sign-out. Every message here is invented for the test.
void main() {
  final day = DateTime(2026, 12, 8, 10, 30);
  SmsTransaction? read(String body, {String sender = 'NBE'}) => parseBankSms(id: 1, sender: sender, body: body, date: day);

  group('reading a message', () {
    test('a card purchase in Arabic: out, the amount (not the balance), the card, the shop', () {
      final t = read('تم خصم مبلغ 1,250.50 جنيه من بطاقتكم رقم ****4821 لدى كارفور في 08/12/2026. الرصيد المتاح 5,000.00 جنيه')!;
      expect((t.direction, t.amount, t.currency, t.lastFour, t.merchant), (SmsDirection.debit, '1250.50', 'EGP', '4821', 'كارفور'));
    });

    test('a card purchase in English, the currency before the amount', () {
      final t = read('Your card ending 1234 was charged EGP 320.00 at UBER TRIP on 08-12-2026. Available balance EGP 9,999.00', sender: 'CIB')!;
      expect((t.direction, t.amount, t.currency, t.lastFour, t.merchant), (SmsDirection.debit, '320.00', 'EGP', '1234', 'UBER TRIP'));
    });

    test('money in: received, or sent to your account', () {
      expect(read('You have received EGP 2,000 via InstaPay', sender: 'InstaPay')!.direction, SmsDirection.credit);
      final t = read('تم تحويل 300 جنيه إلى حسابك عبر إنستاباي')!;
      expect((t.direction, t.amount), (SmsDirection.credit, '300'));
      expect(read('تم إيداع 7,500.00 ج.م في حسابكم')!.direction, SmsDirection.credit);
    });

    test('another currency, Arabic digits, a cash withdrawal', () {
      final usd = read('Purchase of USD 15.99 at NETFLIX.COM with card **9876', sender: 'QNB')!;
      expect((usd.direction, usd.amount, usd.currency, usd.lastFour), (SmsDirection.debit, '15.99', 'USD', '9876'));
      final atm = read('تم سحب ٥٠٠ ج.م من ماكينة الصراف ببطاقة رقم ٤٨٢١')!;
      expect((atm.direction, atm.amount, atm.lastFour), (SmsDirection.debit, '500', '4821'));
    });

    test('Egyptian formats seen on phones (invented values): instant transfers in and out, a top-up, a debit card, a wallet withdrawal, a salary', () {
      final inTransfer = read('تم إضافة تحويل لحظي لحسابكم رقم 1111 بمبلغ 300.00 جم من شخص ما رقم مرجعي 123456789012 يوم 01-01 الساعة 10:00 للمزيد اتصل بـ 10000')!;
      expect((inTransfer.direction, inTransfer.amount, inTransfer.lastFour), (SmsDirection.credit, '300.00', '1111'));
      final outTransfer = read('تم تنفيذ تحويل لحظي من حسابكم رقم 1111 بمبلغ 450.00 جم إلى X*** Y**** رقم مرجعي 123456789012 يوم 01-01 الساعة 10:05 للمزيد اتصل بـ 10000')!;
      expect((outTransfer.direction, outTransfer.amount), (SmsDirection.debit, '450.00'));
      final topUp = read('تم خصم مبلغ 50.25 جم لحظيا باستخدام (شبكة المدفوعات اللحظية) من حسابكم رقم 1111 عند شحن موبايل يوم 01-02 الساعة23:32 مرجع التاجر 1234567890 للمزيد اتصل بـ 10000.')!;
      expect((topUp.direction, topUp.amount, topUp.merchant), (SmsDirection.debit, '50.25', 'شحن موبايل'));
      final card = read('تم خصم 75 EGP  من بطاقة الخصم المباشر رقم 2222  عند FUEL STATION 6 OF OCTOBER  يوم 02/01/27  الساعه 22:18  المتاح 999.99EGP  للمزيد إتصل ب ١٠٠٠٠')!;
      expect((card.direction, card.amount, card.lastFour, card.merchant), (SmsDirection.debit, '75', '2222', 'FUEL STATION 6 OF OCTOBER'));
      final wallet = read('تم سحب مبلغ 200.00 ج.م من محفظتك. رسوم العملية 2.00  ج.م.\nرصيد محفظتك الحالي 10.00 ج.م\n عرض ترويجي http://example.com')!;
      expect((wallet.direction, wallet.amount), (SmsDirection.debit, '200.00'));
      final salary = read('.عميلنا العزيز، تم تحويل راتبكم بمبلغ 1500.00 على كارتك')!;
      expect((salary.direction, salary.amount, salary.currency), (SmsDirection.credit, '1500.00', 'EGP'));
    });

    test('wallets (invented values): money from or to a phone number, in Arabic and English, and a bank transfer as phones show it', () {
      SmsDirection? dir(String b) => read(b, sender: 'VF-Cash')?.direction;
      final got = read('تم استلام مبلغ 100.00 جنيه من رقم 01000000000. رصيدك الحالي 150.00 جنيه', sender: 'VF-Cash')!;
      expect((got.direction, got.amount), (SmsDirection.credit, '100.00'));
      final sent = read('تم تحويل مبلغ 50 جنيه لرقم 01000000000 بنجاح. رصيدك الحالي 100 جنيه', sender: 'VF-Cash')!;
      expect((sent.direction, sent.amount), (SmsDirection.debit, '50'));
      expect(dir('تم تحويل 30.5 جنيه إلى 01100000000'), SmsDirection.debit);
      expect(dir('تم تحويل 30.5 جنيه من 01100000000'), SmsDirection.credit);
      expect(dir('تم إرسال 40 جنيه إلى محفظة 01000000000'), SmsDirection.debit);
      expect(dir('تم ايداع 120 جنيه في محفظتك'), SmsDirection.credit);
      expect(dir('You have received EGP 200.00 from 01200000000. Your balance is EGP 500.00'), SmsDirection.credit);
      expect(dir('Transfer of EGP 75 to 01500000000 was successful'), SmsDirection.debit);
      final bank = read('تم إضافة تحويل لحظي لحسابكم رقم xxx1111 بمبلغ 5 جم من شخص ما رقم مرجعي 123456789012 يوم 2026-01-01 الساعه 14:56 للمزيد اتصل علي 10000')!;
      expect((bank.direction, bank.amount, bank.lastFour), (SmsDirection.credit, '5', '1111'));
      expect(read('تم شحن رصيدك بنجاح'), isNull);
      // e& money's English transfer, with its fee, balance and offer lines.
      final eand = read('75.00 EGP successfully transferred to number 01000000000 Transfer fees is  1.00 EGP. \nYour avaiable wallet balance is 1476.58 EGP and cashback balance is 0.00.\nFor etisalat money balance inquiry call *777*4# with etisalat money enjoy service fixed fee Cashout with EGP 5 & transfer with EGP 1', sender: 'e& Cash')!;
      expect((eand.direction, eand.amount, eand.currency), (SmsDirection.debit, '75.00', 'EGP'));
    });

    test('a bank\'s instant transfer told without «to» (invented values): out, the amount', () {
      final ipn = read('Dear Valued Customer, your IPN Transfer of EGP 1250.00 with transaction no. FT0000000ABC on 2026-01-01 is done successfully, For any assistance, please call 10000.', sender: 'HDB')!;
      expect((ipn.direction, ipn.amount, ipn.currency, ipn.otherFour), (SmsDirection.debit, '1250.00', 'EGP', null));
      expect(kBankSmsSenders, contains('HDB'));
    });

    test('a move between two accounts, as each bank tells it (invented values): both accounts, one move', () {
      final sent = read('تم تحويل مبلغ 700EGP      من حساب رقم xxx1111      الى حساب رقم xxx2222      فى 01-JAN-2026')!;
      expect((sent.direction, sent.amount, sent.lastFour, sent.otherFour), (SmsDirection.debit, '700', '1111', '2222'));
      final came = read('تم اضافة مبلغ 700EGP       الى حساب رقم xxx2222      من حساب رقم xxx1111      فى 01-JAN-2026', sender: 'CIB')!;
      expect((came.direction, came.amount, came.lastFour, came.otherFour), (SmsDirection.credit, '700', '2222', '1111'));
      expect((sent.fromFour, sent.toFour), ('1111', '2222'));
      expect((came.fromFour, came.toFour), ('1111', '2222'));
      expect(sent.transferKey, came.transferKey);
      // A wallet's transfer told the same way is still read by its own words.
      expect(read('تم تحويل 30.5 جنيه من 01100000000')!.direction, SmsDirection.credit);
      expect(SmsTransaction.fromJson(sent.toJson()).otherFour, '2222');
    });

    test('wallet senders as phones name them are asked for (the phone keeps letters and digits, case ignored)', () {
      String fold(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
      bool known(String address) => kBankSmsSenders.map(fold).any((w) => fold(address) == w || (w.length >= 3 && fold(address).contains(w)));
      for (final a in ['VF-Cash', 'Vodafone Cash', 'e& money', 'e& Cash', 'Etisalat Cash', 'Orange Money', 'Orange Cash', 'WE Pay', 'WE', 'InstaPay', 'Banque Misr', 'Telda']) {
        expect(known(a), isTrue, reason: a);
      }
      expect(known('Amazon'), isFalse);
      expect(known('Talabat'), isFalse);
    });

    test('never a code, an offer, a balance alone or a message without an amount', () {
      expect(read('كود التحقق الخاص بك هو 482193 لعملية شراء بمبلغ 500 جنيه'), isNull);
      expect(read('Your OTP for the purchase of EGP 100 is 553201'), isNull);
      expect(read('احصل على خصم 20% على مشترياتك هذا الأسبوع'), isNull);
      expect(read('رصيدك الحالي 3,000 جنيه'), isNull);
      expect(read('تم تفعيل بطاقتك بنجاح'), isNull);
      expect(read(''), isNull);
    });

    test('kept as a suggestion without the message’s text', () {
      final t = read('تم خصم 99 جنيه من بطاقتكم رقم ****4821 لدى صيدلية')!;
      final j = t.toJson();
      expect(j.values.whereType<String>().any((v) => v.contains('تم خصم')), isFalse);
      final back = SmsTransaction.fromJson(j);
      expect((back.key, back.amount, back.lastFour, back.merchant), (t.key, '99', '4821', 'صيدلية'));
    });
  });

  test('the privacy policy the app shows says it, in Arabic and English (direct download only, never sent, off until turned on)', () {
    final j = jsonDecode(File('assets/privacy.json').readAsStringSync()) as Map<String, dynamic>;
    String all(String lang) => jsonEncode(j[lang]);
    expect(all('ar'), contains('رسائل البنك (نسخة التنزيل المباشر من الموقع فقط'));
    expect(all('ar'), contains('نص الرسائل لا يُرسَل إلينا ولا يُحفظ'));
    expect(all('en'), contains('Bank messages (the direct-download version from the website only'));
    expect(all('ar'), isNot(contains('الأذونات: الإنترنت والإشعارات فقط.')));
    expect(j['updated'], '2026-12-09');
  });

  group('the card’s wallet', () {
    PaymentInstrument card(int id, int wallet, String four, {String status = 'active'}) => PaymentInstrument(id: id, walletId: wallet, walletName: 'البنك', kind: InstrumentKind.debitCard, name: 'كارت', lastFour: four, status: status);

    test('the one active payment method with those last four digits; none when unsure', () {
      final s = read('تم خصم 99 جنيه من بطاقتكم رقم ****4821')!;
      expect(instrumentForSms(s, [card(1, 2, '4821'), card(2, 3, '1111')])?.id, 1);
      expect(instrumentForSms(s, [card(1, 2, '4821'), card(2, 3, '4821')]), isNull);
      expect(instrumentForSms(s, [card(1, 2, '4821', status: 'archived')]), isNull);
      expect(instrumentForSms(read('تم خصم 99 جنيه لدى صيدلية')!, [card(1, 2, '4821')]), isNull);
    });
  });

  group('a move between your own accounts', () {
    PaymentInstrument account(int id, int wallet, String name, String four) => PaymentInstrument(id: id, walletId: wallet, walletName: name, kind: InstrumentKind.bankingApp, name: 'الحساب', lastFour: four, status: 'active');
    final mine = [account(1, 10, 'البنك الأول', '1111'), account(2, 20, 'البنك التاني', '2222')];
    SmsTransaction at(int id, String body, {String sender = 'NBE'}) => parseBankSms(id: id, sender: sender, body: body, date: day)!;
    final sent = at(1, 'تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222 فى 01-JAN-2026');
    final came = at(2, 'تم اضافة مبلغ 700EGP الى حساب رقم xxx2222 من حساب رقم xxx1111 فى 01-JAN-2026', sender: 'CIB');

    test('both accounts are yours: one transfer from one wallet to the other, its other bank\'s message hidden', () {
      final move = transferForSms(sent, mine)!;
      expect((move.from.walletId, move.to.walletId), (10, 20));
      expect(transferForSms(came, mine)!.from.walletId, 10);
      expect(visibleSuggestions([sent, came], mine).map((s) => s.smsId), [1]);
    });

    test('only one of them is yours (paying someone): an expense and an income as before', () {
      expect(transferForSms(sent, [mine.first]), isNull);
      expect(visibleSuggestions([sent, came], [mine.first]).map((s) => s.smsId), [1, 2]);
      expect(transferForSms(sent, [account(1, 10, 'أ', '1111'), account(2, 10, 'أ', '2222')]), isNull, reason: 'the same wallet');
    });

    test('recorded as a transfer: its other side goes, now or when it arrives later', () async {
      final source = _FakeSource()..messages = [_sms(1, 'تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222 فى 01-JAN-2026')];
      final sms = BankSms(source: source, store: MemorySmsStateStore(), clock: () => DateTime(2026, 12, 8, 12));
      await sms.enable();
      expect(sms.pending.value, hasLength(1));
      await sms.resolve(sms.pending.value.single, asTransfer: true);
      source.messages = [...source.messages, _sms(2, 'تم اضافة مبلغ 700EGP الى حساب رقم xxx2222 من حساب رقم xxx1111 فى 01-JAN-2026', sender: 'CIB')];
      await sms.scan();
      expect(sms.pending.value, isEmpty);
      // Another move of the same amount between them, a week later, is its own.
      source.messages = [...source.messages, (id: 3, sender: 'NBE', body: 'تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222', date: DateTime(2026, 12, 15, 9))];
      final later = BankSms(source: source, store: sms.store, clock: () => DateTime(2026, 12, 15, 12));
      await later.scan();
      expect(later.pending.value.map((s) => s.smsId), [3]);
    });

    test('both waiting, put aside together', () async {
      final source = _FakeSource()
        ..messages = [
          _sms(1, 'تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222'),
          _sms(2, 'تم اضافة مبلغ 700EGP الى حساب رقم xxx2222 من حساب رقم xxx1111', sender: 'CIB'),
        ];
      final sms = BankSms(source: source, store: MemorySmsStateStore(), clock: () => DateTime(2026, 12, 8, 12));
      await sms.enable();
      expect(sms.pending.value, hasLength(2));
      await sms.resolve(sms.pending.value.first, asTransfer: true);
      expect(sms.pending.value, isEmpty);
    });
  });

  group('which wallet an account number belongs to (asked once)', () {
    PaymentInstrument account(int id, int wallet, String four, {String status = 'active'}) => PaymentInstrument(id: id, walletId: wallet, walletName: 'x', kind: InstrumentKind.bankingApp, name: 'حساب', lastFour: four, status: status);

    test('an account’s number is told from a card’s', () {
      expect(read('تم اضافة مبلغ 700EGP الى حساب رقم xxx2222 من حساب رقم xxx1111')!.lastFourIsAccount, isTrue);
      expect(read('تم إضافة تحويل لحسابكم رقم xxx1111 بمبلغ 5 جم')!.lastFourIsAccount, isTrue);
      expect(read('تم خصم 99 جنيه من بطاقتكم رقم ****4821')!.lastFourIsAccount, isFalse);
      expect(SmsTransaction.fromJson(read('تم إضافة تحويل لحسابكم رقم xxx1111 بمبلغ 5 جم')!.toJson()).lastFourIsAccount, isTrue);
    });

    test('asked about the numbers no active payment method has, and not those put aside', () {
      final move = read('تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222')!;
      expect(unknownEndings(move, const [], const {}), [(four: '1111', account: true), (four: '2222', account: true)]);
      expect(unknownEndings(move, [account(1, 10, '1111')], const {}), [(four: '2222', account: true)]);
      expect(unknownEndings(move, [account(1, 10, '1111', status: 'archived')], const {'2222'}), [(four: '1111', account: true)]);
      expect(unknownEndings(read('تم خصم 99 جنيه لدى صيدلية')!, const [], const {}), isEmpty);
    });

    test('«مش حسابي» is kept on the phone, and forgotten on sign-out', () async {
      final store = MemorySmsStateStore();
      final sms = BankSms(source: _FakeSource(), store: store);
      await sms.ignoreFour('3333');
      final again = BankSms(source: _FakeSource(), store: store);
      await again.load();
      expect(again.ignoredFours, {'3333'});
      await again.forget();
      expect(again.ignoredFours, isEmpty);
    });
  });

  group('turned on, off, and forgotten', () {
    late _FakeSource source;
    late MemorySmsStateStore store;
    var now = DateTime(2026, 12, 8, 12);
    BankSms make() => BankSms(source: source, store: store, clock: () => now);

    setUp(() {
      source = _FakeSource();
      store = MemorySmsStateStore();
      now = DateTime(2026, 12, 8, 12);
    });

    test('off until turned on; a build that can’t read SMS never asks', () async {
      source.isSupported = false;
      final sms = make();
      expect(await sms.enable(), isFalse);
      expect((source.asked, source.reads), (0, 0));
      await sms.scan();
      expect(source.reads, 0);
    });

    test('turned on: the phone is asked once, the last week is read from known senders, each message suggested once', () async {
      source.messages = [_sms(1, 'تم خصم 100 جنيه من بطاقتكم رقم ****4821'), _sms(2, 'كود التحقق 123456')];
      final sms = make();
      expect(await sms.enable(), isTrue);
      expect(source.asked, 1);
      expect(source.lastSince, now.subtract(BankSms.firstLook));
      expect(source.lastSenders, kBankSmsSenders);
      expect(sms.pending.value.map((s) => s.amount), ['100']);
      // Read again (the overlap): never twice.
      await sms.scan();
      expect(sms.pending.value, hasLength(1));
      // Done with: never again, even if the phone shows it again.
      await sms.resolve(sms.pending.value.single);
      await sms.scan();
      expect(sms.pending.value, isEmpty);
    });

    test('a newer reading looks again at the last week once (what the older one skipped), never suggesting twice', () async {
      // Turned on with the first reading: its last look an hour ago, no reading version kept.
      store.value = jsonEncode({'enabled': true, 'lastScan': now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch, 'handled': <String>[], 'pending': <Object>[], 'templates': <Object>[]});
      source.isSupported = true;
      await source.request();
      source.messages = [(id: 9, sender: 'VF-Cash', body: 'تم تحويل مبلغ 50 جنيه لرقم 01000000000', date: now.subtract(const Duration(days: 3)))];
      final sms = make();
      await sms.scan();
      expect(source.lastSince, now.subtract(BankSms.firstLook));
      expect(sms.pending.value.map((s) => s.amount), ['50']);
      await sms.scan();
      expect(source.lastSince!.isAfter(now.subtract(const Duration(hours: 1))), isTrue);
      expect(sms.pending.value, hasLength(1));
      final again = make();
      await again.load();
      await again.scan();
      expect(source.lastSince!.isAfter(now.subtract(const Duration(hours: 1))), isTrue, reason: 'only once');
    });

    test('the phone notices a message on arrival only while on: told on turning on, off, and signing out', () async {
      final sms = make();
      await sms.enable();
      expect(source.configured!.enabled, isTrue);
      expect(source.configured!.senders, containsAll(kBankSmsSenders));
      expect(source.configured!.words['body'], contains('{0}'));
      await sms.disable();
      expect(source.configured!.enabled, isFalse);
      await sms.enable();
      await sms.forget();
      expect(source.configured!.enabled, isFalse);
      expect(source.configured!.senders, isEmpty);
    });

    test('turned on before the notice on arrival existed: its permission asked once a launch (no prompt: the same group)', () async {
      final sms = make();
      await sms.enable();
      final asked = source.asked;
      source.listens = false;
      await sms.scan();
      await sms.scan();
      expect(source.asked, asked + 1);
    });

    test('off: asked whether to turn it on the first time, then every 3 days; never after «متسألنيش تاني» or while on', () async {
      final sms = make();
      expect(await sms.shouldAsk(), isTrue);
      await sms.asked();
      expect(await sms.shouldAsk(), isFalse);
      now = now.add(const Duration(days: 2, hours: 23));
      expect(await make().shouldAsk(), isFalse, reason: 'kept between launches');
      now = now.add(const Duration(hours: 1));
      final later = make();
      expect(await later.shouldAsk(), isTrue);
      await later.enable();
      now = now.add(const Duration(days: 30));
      expect(await later.shouldAsk(), isFalse);
      await later.disable();
      await later.asked(never: true);
      now = now.add(const Duration(days: 300));
      expect(await make().shouldAsk(), isFalse);
      source.isSupported = false;
      final play = BankSms(source: source, store: MemorySmsStateStore(), clock: () => now);
      expect(await play.shouldAsk(), isFalse, reason: 'the Google Play build never asks');
    });

    test('the permission refused, or taken back later: nothing is read', () async {
      source.allow = false;
      final sms = make();
      expect(await sms.enable(), isFalse);
      expect(sms.enabled.value, isFalse);
      source.allow = true;
      expect(await sms.enable(), isTrue);
      source.allow = false; // Taken back in the phone's settings.
      final reads = source.reads;
      await sms.scan();
      expect(source.reads, reads);
    });

    test('turned off: the suggestions go and nothing more is read', () async {
      source.messages = [_sms(1, 'تم خصم 100 جنيه لدى صيدلية')];
      final sms = make();
      await sms.enable();
      await sms.disable();
      expect(sms.pending.value, isEmpty);
      final reads = source.reads;
      await sms.scan();
      expect(source.reads, reads);
    });

    test('kept on the phone between launches; signing out forgets everything', () async {
      source.messages = [_sms(1, 'تم خصم 100 جنيه لدى صيدلية')];
      await make().enable();
      final again = make();
      await again.load();
      expect((again.enabled.value, again.pending.value.length), (true, 1));
      expect(store.value, isNot(contains('تم خصم')));
      await again.forget();
      expect(store.value, isNull);
      final fresh = make();
      await fresh.load();
      expect(fresh.enabled.value, isFalse);
      expect(fresh.pending.value, isEmpty);
    });
  });

  group('screens', () {
    late _FakeSource source;
    late BankSms original;

    setUp(() {
      original = BankSms.instance;
      source = _FakeSource()..messages = [_sms(7, 'تم خصم مبلغ 125.00 جنيه من بطاقتكم رقم ****4821 لدى صيدلية الحي')];
      BankSms.instance = BankSms(source: source, store: MemorySmsStateStore(), clock: () => DateTime(2026, 12, 8, 12));
    });
    tearDown(() => BankSms.instance = original);

    Future<AppRepositories> host(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(390 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repos = demoRepos(transactionsLatency: Duration.zero);
      await tester.pumpWidget(SettingsScope(
        settings: AppSettings(),
        child: Repos(
          repositories: repos,
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: child,
          ),
        ),
      ));
      return repos;
    }

    Future<void> steps(WidgetTester tester, [int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('off: the switch and what it does and never does; no suggestion', (tester) async {
      await host(tester, const BankSmsScreen());
      await steps(tester);
      expect(find.text('قراءة رسائل البنك'), findsOneWidget);
      expect(find.textContaining('نصها مش بيتبعت لمالي'), findsOneWidget);
      expect(find.text('عمليات مقترحة'), findsNothing);
      expect(source.reads, 0);
    });

    testWidgets('on: a suggestion names the card’s wallet; «تسجيل» opens the form filled in, and the saved expense is the only record', (tester) async {
      await tester.runAsync(() => BankSms.instance.enable());
      final repos = await host(tester, const BankSmsScreen());
      await steps(tester);
      expect(find.text('صيدلية الحي'), findsOneWidget);
      expect(find.textContaining('البنك · كارت البنك •••• 4821'), findsOneWidget);
      await tester.tap(find.text('تسجيل'));
      await steps(tester, 12);
      // The add form, filled in: the amount, and the bank's card (its wallet with it).
      expect(find.widgetWithText(TextField, '125.00'), findsOneWidget);
      expect(tester.widget<ChoicePill>(find.widgetWithText(ChoicePill, 'البنك · كارت البنك •••• 4821')).selected, isTrue);
      final category = demoFilterOptions.categories.first.name;
      await tester.ensureVisible(find.text(category).first);
      await tester.tap(find.text(category).first);
      await steps(tester);
      await tester.ensureVisible(find.byType(PrimaryButton).last);
      await tester.tap(find.byType(PrimaryButton).last);
      await steps(tester, 15);
      expect(BankSms.instance.pending.value, isEmpty);
      final page = (await tester.runAsync(() => repos.transactions.fetchPage(TxQuery(kind: TxKind.expense, year: 2026, month: 12, instrumentId: 501))))!;
      expect(page.items.where((r) => r.amount == Money.parse('125')).map((r) => (r.walletId, r.instrumentName, r.description)), [(2, 'كارت البنك', 'صيدلية الحي')]);
    });

    testWidgets('an unknown account number: asked once which wallet; then the two banks’ messages are one transfer', (tester) async {
      source.messages = [
        _sms(1, 'تم تحويل مبلغ 700EGP من حساب رقم xxx1111 الى حساب رقم xxx2222'),
        _sms(2, 'تم اضافة مبلغ 700EGP الى حساب رقم xxx2222 من حساب رقم xxx1111', sender: 'CIB'),
      ];
      await tester.runAsync(() => BankSms.instance.enable());
      final repos = await host(tester, const BankSmsScreen());
      await steps(tester);
      expect(find.text('تسجيل'), findsNWidgets(2), reason: 'not known yet: an expense and an income');
      await tester.tap(find.text('تسجيل').first);
      await steps(tester, 12);
      // Asked about each number once: 1111 → «كاش», 2222 → «البنك».
      for (var i = 0; i < 2; i++) {
        final cash = find.textContaining('آخره 1111').evaluate().isNotEmpty;
        expect(find.textContaining(cash ? 'الحساب اللي آخره 1111' : 'الحساب اللي آخره 2222'), findsOneWidget);
        await tester.tap(find.widgetWithText(ChoicePill, cash ? 'كاش' : 'البنك').last);
        await steps(tester, 2);
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
        await steps(tester, 12);
      }
      await steps(tester, 12); // The payment methods and the cards read again (the demo's own delays).
      final made = (await tester.runAsync(repos.instruments.list))!.where((i) => i.lastFour == '1111' || i.lastFour == '2222').map((i) => (i.lastFour, i.walletId, i.name, i.kind)).toSet();
      expect(made, {('1111', 1, 'حساب •••• 1111', InstrumentKind.bankingApp), ('2222', 2, 'حساب •••• 2222', InstrumentKind.bankingApp)});
      // The form that opens is one transfer, from «كاش» to «البنك».
      expect(find.text('من محفظة'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await steps(tester, 12);
      expect(find.text('تحويل بين حساباتك'), findsOneWidget, reason: 'the two messages are now one suggestion');
    });

    testWidgets('«مش حسابي»: never asked about that number again; the suggestion opens without a wallet', (tester) async {
      source.messages = [_sms(3, 'تم إضافة تحويل لحسابكم رقم xxx3333 بمبلغ 50 جم')];
      await tester.runAsync(() => BankSms.instance.enable());
      await host(tester, const BankSmsScreen());
      await steps(tester);
      await tester.tap(find.text('تسجيل'));
      await steps(tester, 12);
      expect(find.text('الحساب اللي آخره 3333 تبع أنهي محفظة؟'), findsOneWidget);
      await tester.tap(find.text('مش حسابي'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await steps(tester, 12);
      expect(BankSms.instance.ignoredFours, {'3333'});
      expect(find.widgetWithText(TextField, '50'), findsOneWidget, reason: 'the add form, filled in');
      await tester.binding.handlePopRoute();
      await steps(tester, 12);
      await tester.tap(find.text('تسجيل'));
      await steps(tester, 12);
      expect(find.textContaining('آخره 3333'), findsNothing);
    });

    testWidgets('a card number: credit cards are offered too; choosing one keeps the number on the card, and its messages go to it', (tester) async {
      source.messages = [_sms(4, 'تم خصم مبلغ 220.00 جنيه من بطاقتكم رقم ****4771 لدى OPENAI')];
      await tester.runAsync(() => BankSms.instance.enable());
      final repos = await host(tester, const BankSmsScreen());
      await steps(tester);
      await tester.tap(find.text('تسجيل'));
      await steps(tester, 12);
      expect(find.text('الكارت اللي آخره 4771 تبع أنهي محفظة؟'), findsOneWidget);
      expect(find.text('بطاقات الائتمان'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoicePill, 'فيزا البنك •••• 7310'));
      await steps(tester, 2);
      expect(find.text('آخر 4 أرقام المحفوظة للبطاقة (7310) هتتغير لـ 4771.'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await steps(tester, 24);
      expect((await tester.runAsync(() => repos.cards.get(1)))!.lastFour, '4771');
      expect((await tester.runAsync(repos.instruments.list))!.where((i) => i.lastFour == '4771'), isEmpty, reason: 'kept on the card, not as a payment method');
      expect(find.widgetWithText(TextField, '220.00'), findsOneWidget, reason: 'the add form, filled in');
      await tester.binding.handlePopRoute();
      await steps(tester, 12);
      expect(find.textContaining('فيزا البنك · بطاقة ائتمان •••• 4771'), findsOneWidget, reason: 'the next look knows the card');
    });

    test('a credit card\'s own number matches its wallet, never sent as a payment method', () async {
      final card = (await demoRepos().cards.overview()).cards.first;
      final all = withCreditCards(const [], [card]);
      final s = read('تم خصم 99 جنيه من بطاقتكم رقم ****${card.lastFour}')!;
      final i = instrumentForSms(s, all)!;
      expect((i.walletId, i.walletName, instrumentIdForRecord(i)), (card.walletId, card.name, null));
      expect(unknownEndings(s, all, const {}), isEmpty);
    });

    testWidgets('opening the app: each suggestion asked one by one — «مش عملية» drops it, «بعدين» leaves the rest waiting', (tester) async {
      source.messages = [...source.messages, _sms(8, 'تم استلام مبلغ 300 جنيه من رقم 01000000000', sender: 'VF-Cash')];
      await tester.runAsync(() => BankSms.instance.enable());
      late BuildContext ctx;
      await host(tester, Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }));
      bool? later;
      unawaited(confirmBankSmsOnOpen(ctx).then((v) => later = v));
      await steps(tester, 12);
      expect(find.text('أكّد المصروف ده؟'), findsOneWidget);
      expect(find.text('لقيناه في رسالة من NBE — فيه 2 عمليات مستنية'), findsOneWidget);
      await tester.tap(find.text('مش عملية'));
      await steps(tester, 12);
      expect(find.text('أكّد الدخل ده؟'), findsOneWidget);
      expect(find.text('لقيناه في رسالة من VF-Cash'), findsOneWidget);
      await tester.tap(find.text('بعدين'));
      await steps(tester, 12);
      expect(later, isTrue);
      expect(BankSms.instance.pending.value.map((s) => s.amount), ['300']);
    });

    testWidgets('off: «فعّلها» turns it on; «متسألنيش تاني» is kept', (tester) async {
      late BuildContext ctx;
      await host(tester, Builder(builder: (c) {
        ctx = c;
        return const Scaffold();
      }));
      unawaited(askToTurnOnBankSms(ctx));
      await steps(tester, 12);
      expect(find.text('تفعّل قراءة رسائل البنك؟'), findsOneWidget);
      await tester.tap(find.text('فعّلها'));
      await steps(tester, 12);
      await tester.runAsync(() async {});
      await steps(tester, 6);
      expect(BankSms.instance.enabled.value, isTrue);
      await tester.runAsync(() => BankSms.instance.disable());
      unawaited(askToTurnOnBankSms(ctx));
      await steps(tester, 12);
      await tester.tap(find.text('متسألنيش تاني'));
      await steps(tester, 12);
      expect(await tester.runAsync(() => BankSms.instance.shouldAsk()), isFalse);
    });

    testWidgets('«تجاهل» drops it; the home page shows how many wait, and nothing when none', (tester) async {
      await tester.runAsync(() => BankSms.instance.enable());
      await host(tester, const Scaffold(body: BankSmsBanner()));
      await steps(tester);
      expect(find.text('1 عملية من رسائل البنك مستنية تأكيدك'), findsOneWidget);
      await host(tester, const BankSmsScreen());
      await steps(tester);
      await tester.tap(find.text('تجاهل'));
      await steps(tester);
      expect(find.text('صيدلية الحي'), findsNothing);
      await host(tester, const Scaffold(body: BankSmsBanner()));
      await steps(tester);
      expect(find.textContaining('مستنية تأكيدك'), findsNothing);
    });
  });
}

PhoneSms _sms(int id, String body, {String sender = 'NBE'}) => (id: id, sender: sender, body: body, date: DateTime(2026, 12, 8, 9));

class _FakeSource implements SmsSource {
  bool isSupported = true;
  bool allow = true;
  bool _granted = false;
  int asked = 0;
  int reads = 0;
  DateTime? lastSince;
  List<String>? lastSenders;
  List<PhoneSms> messages = const [];

  @override
  Future<bool> supported() async => isSupported;
  @override
  Future<bool> granted() async => isSupported && allow && _granted;
  @override
  Future<bool> request() async {
    asked++;
    _granted = allow;
    return allow;
  }

  @override
  Future<List<PhoneSms>> inbox({required DateTime since, required List<String> senders}) async {
    reads++;
    lastSince = since;
    lastSenders = senders;
    return [for (final m in messages) if (m.date.isAfter(since)) m];
  }

  bool listens = true;
  ({bool enabled, List<String> senders, Map<String, String> words})? configured;

  @override
  Future<bool> listening() async => listens;
  @override
  Future<void> configure({required bool enabled, required List<String> senders, required Map<String, String> words}) async =>
      configured = (enabled: enabled, senders: senders, words: words);
}
