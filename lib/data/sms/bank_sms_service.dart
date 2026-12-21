import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mally_sms/mally_sms.dart';

import '../cards/cards_repository.dart';
import '../wallets/payment_instruments.dart';
import 'bank_sms_parser.dart';
import 'sms_templates.dart';

/// «قراءة رسائل البنك» (P2): off until the user turns it on and the phone allows it; the direct-download Android build
/// only. When on, each time the app opens it reads the messages of known bank and wallet senders received since its
/// last look and suggests a record for each — nothing is recorded until the user confirms it. A message is suggested
/// once. Only what a suggestion needs is kept, on the phone (encrypted); the message's text is never kept or sent.
/// Turning it off stops reading and drops the suggestions; signing out forgets everything.
/// While on, the phone also notices a bank message the moment it arrives and shows a notification (the direct build's
/// RECEIVE_SMS): the app reads it when opened and asks the user to confirm it. While off, it asks every [askEvery]
/// whether to turn it on (until «متسألنيش تاني»).

/// The phone's messages (the [MallySms] plugin, or a fake in tests).
abstract interface class SmsSource {
  Future<bool> supported();
  Future<bool> granted();
  Future<bool> request();
  Future<List<PhoneSms>> inbox({required DateTime since, required List<String> senders});
  /// A message arriving is noticed at once.
  Future<bool> listening();
  /// What the phone needs to notice a message while the app is closed.
  Future<void> configure({required bool enabled, required List<String> senders, required Map<String, String> words});
}

class PhoneSmsSource implements SmsSource {
  const PhoneSmsSource();

  @override
  Future<bool> supported() => MallySms.supported();
  @override
  Future<bool> granted() => MallySms.granted();
  @override
  Future<bool> request() => MallySms.request();
  @override
  Future<List<PhoneSms>> inbox({required DateTime since, required List<String> senders}) => MallySms.inbox(since: since, senders: senders);
  @override
  Future<bool> listening() => MallySms.listening();
  @override
  Future<void> configure({required bool enabled, required List<String> senders, required Map<String, String> words}) => MallySms.configure(
        enabled: enabled,
        senders: senders,
        title: words['title'],
        body: words['body'],
        channel: words['channel'],
        channelDescription: words['channelDescription'],
      );
}

/// Where the state is kept: the phone's encrypted storage (or memory in tests).
abstract interface class SmsStateStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureSmsStateStore implements SmsStateStore {
  const SecureSmsStateStore();

  static const _storage = FlutterSecureStorage();
  static const _key = 'mally.sms.state';

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _key);
}

class MemorySmsStateStore implements SmsStateStore {
  String? value;

  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
  @override
  Future<void> delete() async => value = null;
}

/// A message read by the administrator's templates first (the sender's own first), else by the general reading.
SmsTransaction? readSms(PhoneSms m, List<SmsTemplateRule> templates) {
  final r = readWithTemplates(templates, m.body, sender: m.sender);
  if (r == null) return parseBankSms(id: m.id, sender: m.sender, body: m.body, date: m.date);
  return SmsTransaction(
    smsId: m.id,
    sender: m.sender,
    date: m.date,
    direction: r.rule.direction == 'credit' ? SmsDirection.credit : SmsDirection.debit,
    amount: r.read.amount,
    currency: r.rule.currency,
    lastFour: r.read.card,
    merchant: r.read.merchant,
  );
}

/// Where a suggestion's money is: the wallet of the active payment method whose last four digits the message names.
/// A credit card's own last four (its card settings) read as one more way to pay: a message about it goes to the
/// card's wallet. Never sent as a payment method: its id is the card's, negated ([isCreditCardEnding]).
List<PaymentInstrument> withCreditCards(List<PaymentInstrument> instruments, List<CreditCard> cards) => [
      ...instruments,
      for (final c in cards)
        if (c.status != 'archived' && RegExp(r'^\d{4}$').hasMatch(c.lastFour ?? ''))
          PaymentInstrument(id: -c.id, walletId: c.walletId, walletName: c.name, kind: InstrumentKind.other, name: 'بطاقة ائتمان', lastFour: c.lastFour),
    ];

/// One of [withCreditCards]'s: a credit card, not a payment method.
bool isCreditCardEnding(PaymentInstrument i) => i.id < 0;

/// The payment method to send with a record ([isCreditCardEnding] has none: its wallet is the card).
int? instrumentIdForRecord(PaymentInstrument? i) => i == null || isCreditCardEnding(i) ? null : i.id;

PaymentInstrument? instrumentForSms(SmsTransaction s, List<PaymentInstrument> instruments) {
  final four = s.lastFour;
  if (four == null) return null;
  final matches = [for (final i in instruments) if (i.isActive && i.lastFour == four) i];
  return matches.length == 1 ? matches.single : null;
}

/// A move between two of the user's own accounts: both accounts the message names are payment methods on two
/// different wallets. Null otherwise (then it is an expense or an income, as before).
({PaymentInstrument from, PaymentInstrument to})? transferForSms(SmsTransaction s, List<PaymentInstrument> instruments) {
  final fromFour = s.fromFour, toFour = s.toFour;
  if (fromFour == null || toFour == null) return null;
  PaymentInstrument? one(String four) {
    final m = [for (final i in instruments) if (i.isActive && i.lastFour == four) i];
    return m.length == 1 ? m.single : null;
  }
  final from = one(fromFour), to = one(toFour);
  if (from == null || to == null || from.walletId == to.walletId) return null;
  return (from: from, to: to);
}

/// The same move told by both banks (one message from each account) is one suggestion: the first one stays, the other
/// side is [partnersOf] it. Only for a move between the user's own accounts ([transferForSms]).
bool _sameMove(SmsTransaction a, SmsTransaction b) =>
    a.key != b.key && a.transferKey != null && a.transferKey == b.transferKey && a.date.difference(b.date).inHours.abs() <= 48;

/// The other side of [s] waiting in [pending] (the receiving bank's message of the same transfer).
List<SmsTransaction> partnersOf(SmsTransaction s, List<SmsTransaction> pending) => [for (final p in pending) if (_sameMove(s, p)) p];

/// What waits for the user, each move between own accounts once (its other side hidden), oldest first.
List<SmsTransaction> visibleSuggestions(List<SmsTransaction> pending, List<PaymentInstrument> instruments) {
  final hidden = <String>{};
  final out = <SmsTransaction>[];
  for (final s in pending) {
    if (hidden.contains(s.key)) continue;
    out.add(s);
    if (transferForSms(s, instruments) != null) hidden.addAll(partnersOf(s, pending).map((p) => p.key));
  }
  return out;
}

/// The account and card numbers a message names that no active payment method has yet (and that the user didn't put
/// aside with «مش حسابي»): the app asks once for each which wallet it belongs to. Its own account first.
List<({String four, bool account})> unknownEndings(SmsTransaction s, List<PaymentInstrument> instruments, Set<String> ignored) {
  final known = {for (final i in instruments) if (i.isActive && i.lastFour != null) i.lastFour!};
  return [
    if (s.lastFour != null && !known.contains(s.lastFour) && !ignored.contains(s.lastFour)) (four: s.lastFour!, account: s.lastFourIsAccount),
    if (s.otherFour != null && !known.contains(s.otherFour) && !ignored.contains(s.otherFour) && s.otherFour != s.lastFour) (four: s.otherFour!, account: true),
  ];
}

String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

class BankSms {
  BankSms({this.source = const PhoneSmsSource(), this.store = const SecureSmsStateStore(), DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// The app's own (a test may put another in its place).
  static BankSms instance = BankSms();

  final SmsSource source;
  final SmsStateStore store;
  final DateTime Function() _clock;

  /// How far back the first look goes when it is turned on.
  static const firstLook = Duration(days: 7);

  /// While off, how often it asks whether to turn it on.
  static const askEvery = Duration(days: 3);

  /// At most this many messages are remembered as already suggested.
  static const _rememberAtMost = 1000;

  /// This build may read SMS (null until known).
  final supported = ValueNotifier<bool?>(null);
  final enabled = ValueNotifier<bool>(false);

  /// The suggestions waiting for the user, oldest first.
  final pending = ValueNotifier<List<SmsTransaction>>(const []);
  final lastScan = ValueNotifier<DateTime?>(null);

  List<String> _handled = [];

  /// Numbers the user said aren't theirs («مش حسابي»): never asked about again.
  Set<String> _ignoredFours = {};
  Set<String> get ignoredFours => Set.unmodifiable(_ignoredFours);

  /// «مش حسابي»: this number is never asked about again (its messages still suggest records, without a wallet).
  Future<void> ignoreFour(String four) async {
    await load();
    _ignoredFours = {..._ignoredFours, four};
    await _save();
  }

  /// How each bank writes its messages, taught by the administrator (the last downloaded, kept for offline looks).
  List<SmsTemplateRule> _templates = const [];

  /// Downloads the active templates (set by the app once signed in; none in tests or the demo).
  Future<List<SmsTemplateRule>> Function()? templatesSource;
  bool _loaded = false;
  DateTime? _askedAt;
  bool _neverAsk = false;
  bool _askedToListen = false;

  /// The notice's words in the app's language (set by the app; {0} the amount, {1} the sender).
  Map<String, String> noticeWords = const {
    'title': 'عملية من رسائل البنك',
    'body': '{0} — {1}. افتح مالي وأكّدها.',
    'channel': 'رسائل البنك',
    'channelDescription': 'عملية لقيناها في رسالة بنك أو محفظة، مستنية تأكيدك.',
  };
  /// The reading that made the last look ([kBankSmsReaderVersion]); 1 before it was kept.
  int _reader = kBankSmsReaderVersion;
  Future<void>? _scanning;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    supported.value = await source.supported().catchError((_) => false);
    final raw = await store.read().catchError((_) => null);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      enabled.value = j['enabled'] == true && supported.value == true;
      lastScan.value = j['lastScan'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['lastScan'] as int);
      _reader = j['reader'] as int? ?? 1;
      _askedAt = j['askedAt'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['askedAt'] as int);
      _neverAsk = j['neverAsk'] == true;
      _handled = [for (final k in j['handled'] as List? ?? const []) k as String];
      _ignoredFours = {for (final k in j['ignoredFours'] as List? ?? const []) k as String};
      pending.value = [for (final p in j['pending'] as List? ?? const []) SmsTransaction.fromJson(Map<String, dynamic>.from(p as Map))];
      _templates = [for (final t in j['templates'] as List? ?? const []) SmsTemplateRule.fromJson(Map<String, dynamic>.from(t as Map))];
    } catch (_) {
      await store.delete();
    }
  }

  Future<void> _save() => store.write(jsonEncode({
        'enabled': enabled.value,
        'lastScan': lastScan.value?.millisecondsSinceEpoch,
        'reader': _reader,
        'askedAt': _askedAt?.millisecondsSinceEpoch,
        'neverAsk': _neverAsk,
        'handled': _handled,
        'ignoredFours': _ignoredFours.toList(),
        'pending': [for (final p in pending.value) p.toJson()],
        'templates': [for (final t in _templates) t.toJson()],
      }));

  /// Turns it on: asks the phone (once), then looks at the last [firstLook]. False when not allowed.
  Future<bool> enable() async {
    await load();
    if (supported.value != true) return false;
    if (!await source.request()) return false;
    enabled.value = true;
    lastScan.value ??= _clock().subtract(firstLook);
    await _save();
    await _configure();
    await scan();
    return true;
  }

  /// Turns it off: no message is read any more, and the waiting suggestions are dropped.
  Future<void> disable() async {
    enabled.value = false;
    pending.value = const [];
    await _save();
    await _configure();
  }

  /// The phone notices a message on arrival only while on, from the same senders the reading asks for.
  Future<void> _configure() => source
      .configure(enabled: enabled.value && supported.value == true, senders: {...kBankSmsSenders, for (final t in _templates) t.sender}.toList(), words: noticeWords)
      .catchError((_) {});

  /// Off (and this build can read SMS): time to ask whether to turn it on — the first time, then every [askEvery],
  /// never after «متسألنيش تاني».
  Future<bool> shouldAsk() async {
    await load();
    if (supported.value != true || enabled.value || _neverAsk) return false;
    final at = _askedAt;
    return at == null || !_clock().isBefore(at.add(askEvery));
  }

  /// The question was answered (or put off): asked again after [askEvery], or never.
  Future<void> asked({bool never = false}) async {
    await load();
    _askedAt = _clock();
    if (never) _neverAsk = true;
    await _save();
  }

  /// Reads what came since the last look (only when on and allowed), once at a time.
  Future<void> scan() => _scanning ??= _scan().whenComplete(() => _scanning = null);

  Future<void> _scan() async {
    await load();
    if (!enabled.value || supported.value != true) return;
    if (!await source.granted().catchError((_) => false)) return; // Taken back in the phone's settings.
    final fetch = templatesSource;
    if (fetch != null) {
      try {
        _templates = await fetch();
      } catch (_) {
        // Offline or an older server: the last downloaded templates.
      }
    }
    final now = _clock();
    // Turned on before the notice on arrival existed: its permission (the same group, so no prompt), once a launch.
    if (!_askedToListen && !await source.listening().catchError((_) => false)) {
      _askedToListen = true;
      await source.request().catchError((_) => false);
    }
    final week = now.subtract(firstLook);
    var since = lastScan.value ?? week;
    // A newer reading (more wallets and wordings) looks again at the last week once; nothing is suggested twice.
    if (_reader < kBankSmsReaderVersion && since.isAfter(week)) since = week;
    final senders = {...kBankSmsSenders, for (final t in _templates) t.sender}.toList();
    final messages = await source.inbox(since: since, senders: senders);
    final known = {..._handled, for (final p in pending.value) p.key};
    final found = <SmsTransaction>[];
    for (final m in messages) {
      final t = readSms(m, _templates);
      if (t == null || known.contains(t.key)) continue;
      // The other bank's message of a transfer already recorded (or put aside) as one.
      if (_transferHandled(t)) {
        _handled.add(t.key);
        continue;
      }
      known.add(t.key);
      found.add(t);
    }
    // A little overlap: a message that lands while reading is looked at again next time (never suggested twice).
    lastScan.value = now.subtract(const Duration(minutes: 5));
    _reader = kBankSmsReaderVersion;
    await _configure();
    if (found.isNotEmpty) pending.value = [...pending.value, ...found];
    await _save();
  }

  bool _transferHandled(SmsTransaction t) {
    final key = t.transferKey;
    if (key == null) return false;
    return [-2, -1, 0, 1, 2].any((d) => _handled.contains('$key:${_day(t.date.add(Duration(days: d)))}'));
  }

  /// The suggestion is done with (recorded or not wanted): never suggested again. [asTransfer]: it was a move between
  /// the user's own accounts — its other side (waiting, or arriving later from the other bank) goes with it.
  Future<void> resolve(SmsTransaction s, {bool asTransfer = false}) async {
    final done = {s.key, if (asTransfer) ...partnersOf(s, pending.value).map((p) => p.key)};
    pending.value = [for (final p in pending.value) if (!done.contains(p.key)) p];
    _handled = [..._handled.where((k) => !done.contains(k)), ...done, if (asTransfer && s.transferKey != null) '${s.transferKey}:${_day(s.date)}'];
    if (_handled.length > _rememberAtMost) _handled = _handled.sublist(_handled.length - _rememberAtMost);
    await _save();
  }

  /// Signing out: everything forgotten (it is turned on again by the next account, if wanted).
  Future<void> forget() async {
    enabled.value = false;
    pending.value = const [];
    lastScan.value = null;
    _reader = kBankSmsReaderVersion;
    _askedAt = null;
    _neverAsk = false;
    _handled = [];
    _ignoredFours = {};
    _templates = const [];
    await store.delete().catchError((_) {});
    await source.configure(enabled: false, senders: const [], words: noticeWords).catchError((_) {});
  }
}
