/// Reading a bank's SMS on the phone («رسائل البنك», P2): the amount, its currency, whether money left or came in, the
/// card's last four digits and the shop — never kept as text. Messages differ by bank and change over time, so this
/// reads what most Egyptian bank and wallet messages share, in Arabic and in English, and gives up (null) on anything
/// it can't read with confidence: a code, an offer, a message without an amount. The user confirms every record.
library;

/// Senders the phone is asked for (letters and digits, case ignored, matched on the phone itself): banks and wallets
/// in Egypt. Any other message is never read.
const List<String> kBankSmsSenders = [
  'NBE', 'AlAhly', 'Ahly', 'BanqueMisr', 'BMisr', 'CIB', 'QNB', 'AlexBank', 'HSBC', 'ADIB', 'FAB', 'FABMisr', 'ENBD', //
  'EmiratesNBD', 'AAIB', 'SAIB', 'BDC', 'Mashreq', 'CAE', 'AttijariWafa', 'AUB', 'Housing', 'NBK', 'Kuwait', 'Suez',
  'UBE', 'HDB', 'HDBank', 'Midbank', 'EGBank', 'AIB', 'ABK', 'Baraka', 'FaisalBank', 'InstaPay', 'IPN', 'VFCash', 'Vodafone',
  'EtisalatCash', 'eand', 'OrangeCash', 'WEPay', 'Fawry', 'ValU', 'Meeza',
  // Wallets under other names: «Vodafone Cash», «e& money» and «e& Cash» (once Etisalat Cash), «Orange Money», WE, and the apps' own.
  'VodafoneCash', 'Etisalat', 'emoney', 'eandmoney', 'eCash', 'eandCash', 'Orange', 'OrangeMoney', 'WE', 'Telda', 'Halan', 'Khazna', 'MyFawry',
  'Momkn', 'BMWallet', 'AhlyWallet', 'Paymob',
];

/// The reading's version: a newer one looks again at the last [BankSms.firstLook] once (what an older one skipped).
const int kBankSmsReaderVersion = 4;

enum SmsDirection { debit, credit }

/// What a bank message said, as a record to suggest (the message's own text is not kept).
class SmsTransaction {
  const SmsTransaction({required this.smsId, required this.sender, required this.date, required this.direction, required this.amount, required this.currency, this.lastFour, this.merchant, this.otherFour, this.lastFourIsAccount = false});

  factory SmsTransaction.fromJson(Map<String, dynamic> j) => SmsTransaction(
        smsId: j['smsId'] as int,
        sender: j['sender'] as String,
        date: DateTime.fromMillisecondsSinceEpoch(j['date'] as int),
        direction: j['direction'] == 'credit' ? SmsDirection.credit : SmsDirection.debit,
        amount: j['amount'] as String,
        currency: j['currency'] as String? ?? 'EGP',
        lastFour: j['lastFour'] as String?,
        merchant: j['merchant'] as String?,
        otherFour: j['otherFour'] as String?,
        lastFourIsAccount: j['account'] == true,
      );

  final int smsId;
  final String sender;
  final DateTime date;
  final SmsDirection direction;

  /// A plain decimal ("1250.50").
  final String amount;
  final String currency;
  final String? lastFour;
  final String? merchant;

  /// A move between two accounts the message names both of («من حساب رقم xxx4321 الى حساب رقم xxx8765»): the other
  /// account's last four ([lastFour] is the one this message is about: the account money left, or came into).
  final String? otherFour;

  /// [lastFour] is a bank account's (the message says «حساب» / "account" before it), not a card's.
  final bool lastFourIsAccount;

  /// Money from [fromFour] to [toFour] (both named), whichever side the message was sent from.
  String? get fromFour => otherFour == null ? null : (direction == SmsDirection.debit ? lastFour : otherFour);
  String? get toFour => otherFour == null ? null : (direction == SmsDirection.debit ? otherFour : lastFour);

  /// The same move as told by the account on its other side (the bank that sent it, and the one that received it).
  String? get transferKey => otherFour == null ? null : 'xfer:$amount:$currency:$fromFour:$toFour';

  /// One message is suggested once, whatever happens to it.
  String get key => 'sms:$smsId:${date.millisecondsSinceEpoch}';

  Map<String, dynamic> toJson() => {
        'smsId': smsId,
        'sender': sender,
        'date': date.millisecondsSinceEpoch,
        'direction': direction.name,
        'amount': amount,
        'currency': currency,
        'lastFour': ?lastFour,
        'merchant': ?merchant,
        'otherFour': ?otherFour,
        if (lastFourIsAccount) 'account': true,
      };
}

const _digits = {'٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4', '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9', '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4', '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9', '٫': '.', '٬': ','};

String _normalize(String s) => s.split('').map((c) => _digits[c] ?? c).join().replaceAll(RegExp(r'\s+'), ' ').trim();

final _code = RegExp(r'\b(otp|one[- ]time|verification|passcode|password|pin)\b|كود|رمز التحقق|الرمز السري|كلمة السر|كلمة المرور|الرقم السري|رمز التفعيل', caseSensitive: false);

/// What follows a balance word, to its sentence's end: a balance is never the amount moved.
final _balance = RegExp(r'(available balance|avail(?:able)?\.? ?bal(?:ance)?|avl\.? ?bal|current balance|\bbalance\b|\bbal\b|الرصيد|رصيدك|رصيد متاح|رصيدكم)[^.\n]*', caseSensitive: false);

final _credit = RegExp(
  r'\b(credited|received|deposit(?:ed)?|refund(?:ed)?|reversal|incoming|added to)\b|إيداع|ايداع|إضافة|اضافة|أضيف|اضيف|استلام|استلمت|وارد|إلى حسابك|الى حسابك|لحسابك|في حسابك|استرداد|راتب',
  caseSensitive: false,
);
final _debit = RegExp(
  r'\b(debited|charged|purchase|spent|paid|payment|withdrawn|withdrawal|sent|transferred to|transfer to|used for|pos|atm)\b|خصم|سحب|شراء|مشتريات|دفع|سداد|تحويل إلى|تحويل الى|من حسابك|من بطاقتك|من بطاقتكم',
  caseSensitive: false,
);

/// A transfer told without saying where («تم تحويل مبلغ …», «your IPN Transfer of EGP …»): out, when nothing else says.
final _sentTransfer = RegExp(r'\b(?:ipn |instapay )?transfer of\b|تم تحويل|تحويل مبلغ', caseSensitive: false);

/// Money that came to the user's own account / card / wallet: in, whatever word moved it («تحويل إلى حسابك»).
final _toYou = RegExp(r'(?:إلى|الى|ل|في|على) ?(?:حسابك|حسابكم|بطاقتك|بطاقتكم|كارتك|كارتكم|محفظتك)|\bto your (?:account|card|wallet)\b', caseSensitive: false);
/// A wallet's transfer names the other phone or wallet: to it is out, from it is in («تحويل مبلغ 50 جنيه لرقم 010…»).
final _toNumber = RegExp(r'(?:^|\s)(?:(?:إلى|الى) |لـ ?|ل)(?:رقم|الرقم|محفظة|المحفظة|موبايل|0\d{9})|\bto (?:number|mobile|wallet|0\d{9})', caseSensitive: false);
final _fromNumber = RegExp(r'(?:^|\s)من (?:رقم|الرقم|محفظة|المحفظة|موبايل|0\d{9})|\bfrom (?:number|mobile|wallet|0\d{9})', caseSensitive: false);
final _fromYou = RegExp(r'من (?:حسابك|حسابكم|بطاقتك|بطاقتكم|كارتك|كارتكم|محفظتك)|\bfrom your (?:account|card|wallet)\b', caseSensitive: false);

/// The two accounts of a move between accounts: «من حساب رقم xxx4321» and «الى حساب رقم xxx8765» (from / to account …1234).
final _fromAccount = RegExp(r'من حساب(?: رقم)?\s*[:#]?\s*[x*X]*\s*(\d{4})\b|\bfrom (?:account|acc(?:t)?\.?|a/c)(?: no\.?| number)?\s*[:#]?\s*[x*X]*\s*(\d{4})\b', caseSensitive: false);
final _toAccount = RegExp(r'(?:إلى|الى|ل) ?حساب(?: رقم)?\s*[:#]?\s*[x*X]*\s*(\d{4})\b|\bto (?:account|acc(?:t)?\.?|a/c)(?: no\.?| number)?\s*[:#]?\s*[x*X]*\s*(\d{4})\b', caseSensitive: false);

const _currency = r'(EGP|L\.?E\.?|E\.?G\.?P\.?|USD|US\$|\$|EUR|SAR|AED|GBP|QAR|جنيه (?:استرليني|إسترليني)|جنيه(?: مصري)?|جنيها|جم|ج\.م\.?|دولار|يورو|ريال(?: سعودي| قطري)?|درهم)';
const _number = r'(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)';
final _amountAfter = RegExp('$_currency\\s*$_number', caseSensitive: false);
final _amountBefore = RegExp('$_number\\s*$_currency', caseSensitive: false);
final _amountWord = RegExp('(?:مبلغ|amount(?: of)?)\\s*:?\\s*$_number', caseSensitive: false);

final _lastFour = RegExp(
  r'(?:\*+|x{2,}|ending(?: with| in)?|ends with|card no\.?|card|رقم|المنتهية ب|المنتهي ب|تنتهي ب|بطاقة)\s*[:#]?\s*\*{0,6}\s*(\d{4})\b',
  caseSensitive: false,
);
// (Dart's \b knows Latin letters only: an Arabic word ends at a space.)
final _merchant = RegExp(r'(?:\bat\b|لدى|لدي|عند)\s+(.+?)(?=\s+(?:on\b|at\b|في |بتاريخ|يوم )|\s+\d{1,2}[/-]\d|[,;\n]|\.(?:\s|$)|$)', caseSensitive: false);

String _currencyOf(String s) {
  final c = s.toUpperCase().replaceAll('.', '');
  if (c.contains('USD') || c.contains(r'$') || s.contains('دولار')) return 'USD';
  if (c.contains('EUR') || s.contains('يورو')) return 'EUR';
  if (c.contains('QAR') || s.contains('قطري')) return 'QAR';
  if (c.contains('SAR') || s.contains('ريال')) return 'SAR';
  if (c.contains('AED') || s.contains('درهم')) return 'AED';
  if (c.contains('GBP') || s.contains('استرليني') || s.contains('إسترليني')) return 'GBP';
  return 'EGP';
}

/// A bank message as a record to suggest, or null when it isn't one (a code, an offer, nothing to read with confidence).
SmsTransaction? parseBankSms({required int id, required String sender, required String body, required DateTime date}) {
  final text = _normalize(body);
  if (text.isEmpty || _code.hasMatch(text)) return null;
  final moved = text.replaceAll(_balance, ' ');

  // Money in or out: the first word that says so.
  final credit = _credit.firstMatch(moved);
  final debit = _debit.firstMatch(moved);
  final SmsDirection direction;
  final toYou = _toYou.hasMatch(moved) && !_fromYou.hasMatch(moved);
  final toNumber = _toNumber.hasMatch(moved), fromNumber = _fromNumber.hasMatch(moved);
  final sentTransfer = credit == null && debit == null && !toYou && toNumber == fromNumber && _sentTransfer.hasMatch(moved);
  if (credit == null && debit == null && !toYou && toNumber == fromNumber && !sentTransfer) return null;
  if (sentTransfer) {
    direction = SmsDirection.debit;
  } else if (toYou) {
    direction = SmsDirection.credit;
  } else if (credit == null && debit == null) {
    direction = toNumber ? SmsDirection.debit : SmsDirection.credit;
  } else if (credit != null && debit != null && toNumber != fromNumber) {
    direction = toNumber ? SmsDirection.debit : SmsDirection.credit;
  } else if (credit == null) {
    direction = SmsDirection.debit;
  } else if (debit == null) {
    direction = SmsDirection.credit;
  } else {
    direction = debit.start <= credit.start ? SmsDirection.debit : SmsDirection.credit;
  }

  // The amount: the first one with a currency (either side of it), else one after «مبلغ».
  final candidates = [
    for (final m in _amountAfter.allMatches(moved)) (at: m.start, number: m.group(2)!, currency: _currencyOf(m.group(1)!)),
    for (final m in _amountBefore.allMatches(moved)) (at: m.start, number: m.group(1)!, currency: _currencyOf(m.group(2)!)),
  ]..sort((a, b) => a.at.compareTo(b.at));
  var number = candidates.isEmpty ? null : candidates.first.number;
  var currency = candidates.isEmpty ? 'EGP' : candidates.first.currency;
  if (number == null) {
    final w = _amountWord.firstMatch(moved);
    if (w == null) return null;
    number = w.group(1)!;
    currency = 'EGP';
  }
  final amount = number.replaceAll(',', '');
  final value = double.tryParse(amount);
  if (value == null || value <= 0) return null;

  var four = _lastFour.firstMatch(moved)?.group(1);
  String? other;
  final from = _fromAccount.firstMatch(moved), to = _toAccount.firstMatch(moved);
  final fromFour = from == null ? null : from.group(1) ?? from.group(2);
  final toFour = to == null ? null : to.group(1) ?? to.group(2);
  if (fromFour != null && toFour != null && fromFour != toFour) {
    four = direction == SmsDirection.debit ? fromFour : toFour;
    other = direction == SmsDirection.debit ? toFour : fromFour;
  }
  var merchant = _merchant.firstMatch(moved)?.group(1)?.trim();
  if (merchant != null && (merchant.isEmpty || RegExp(r'^\d').hasMatch(merchant))) merchant = null;
  if (merchant != null && merchant.length > 40) merchant = merchant.substring(0, 40).trim();

  return SmsTransaction(smsId: id, sender: sender, date: date, direction: direction, amount: amount, currency: currency, lastFour: four, merchant: merchant, otherFour: other, lastFourIsAccount: four != null && (other != null || RegExp('(?:حساب|account|acc\\.?|a/c)[^\\d]{0,20}$four', caseSensitive: false).hasMatch(moved)));
}
