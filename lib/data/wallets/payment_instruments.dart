import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../transactions/transaction_models.dart' show InstrumentOption;
import 'wallets_repository.dart';

/// Payment instruments (P1·S7, the server's /api/instruments and the web's features/instruments): how a wallet's
/// money is reached — a debit card, InstaPay, a banking app. An instrument holds no balance: the wallet it draws on is
/// the only thing with one, and no figure anywhere changes with it. The server applies every rule again; these only
/// keep the screens from offering what it would refuse.

/// The kinds (INSTRUMENT_KINDS) with their Arabic labels (INSTRUMENT_KIND_LABELS).
enum InstrumentKind {
  debitCard('debit_card', 'بطاقة خصم مباشر'),
  prepaidCard('prepaid_card', 'بطاقة مسبقة الدفع'),
  instapay('instapay', 'إنستاباي'),
  bankingApp('banking_app', 'تطبيق البنك'),
  walletApp('wallet_app', 'تطبيق المحفظة'),
  other('other', 'أخرى');

  const InstrumentKind(this.api, this.label);

  final String api;

  /// Arabic key for `context.t`.
  final String label;

  static InstrumentKind fromApi(String? v) => values.firstWhere((k) => k.api == v, orElse: () => InstrumentKind.other);
}

/// The master-data statuses' labels (MASTER_STATUS_LABELS).
const instrumentStatusLabels = {'active': 'نشط', 'inactive': 'موقوف', 'archived': 'مؤرشف'};

/// An instrument as the API returns it (PaymentInstrument): the wallet it draws on and how many records used it.
class PaymentInstrument {
  const PaymentInstrument({
    required this.id,
    required this.walletId,
    required this.walletName,
    required this.kind,
    required this.name,
    this.provider,
    this.lastFour,
    this.status = 'active',
    this.notes,
    this.usageCount = 0,
    this.fee = const WalletFeeRule(),
  });

  factory PaymentInstrument.fromJson(Json j) => PaymentInstrument(
        id: j['id'] as int,
        walletId: j['walletId'] as int,
        walletName: j.str('walletName') ?? '',
        kind: InstrumentKind.fromApi(j.str('kind')),
        name: j['name'] as String,
        provider: j.str('provider'),
        lastFour: j.str('lastFour'),
        status: j.str('status') ?? 'active',
        notes: j.str('notes'),
        usageCount: j['usageCount'] as int? ?? 0,
        fee: WalletFeeRule.fromJson(j),
      );

  final int id;
  final int walletId;
  final String walletName;
  final InstrumentKind kind;
  final String name;
  final String? provider;

  /// Only a card's last four digits are ever kept.
  final String? lastFour;

  /// active · inactive · archived
  final String status;
  final String? notes;

  /// Records made with it: one in use is archived when removed, never deleted.
  final int usageCount;

  /// Its own fee («رسوم وسيلة الدفع», server 0136: InstaPay's): turned on, it is the fee of what is paid with it in
  /// place of the wallet's; off (and on servers before 0136), the wallet's applies.
  final WalletFeeRule fee;

  bool get isActive => status == 'active';

  /// As a list filter's choice.
  InstrumentOption get option => InstrumentOption(id: id, walletId: walletId, name: name, lastFour: lastFour, status: status);
}

/// What the instrument form sends (instrumentCreateSchema / instrumentUpdateSchema; both strict).
class InstrumentInput {
  const InstrumentInput({required this.walletId, required this.kind, required this.name, this.provider = '', this.lastFour = '', this.status = 'active', this.notes = '', this.fee});

  final int walletId;
  final InstrumentKind kind;
  final String name;
  final String provider;
  final String lastFour;
  final String status;
  final String notes;

  /// Its own fee rule; null sends none (a server before 0136 refuses the fields, so they go only when used).
  final WalletFeeRule? fee;

  Json toJson() => {
        'walletId': walletId,
        'kind': kind.api,
        'name': name.trim(),
        'provider': provider.trim(),
        'lastFour': lastFour.trim(),
        'status': status,
        'notes': notes.trim(),
        ...?fee?.toJson(),
      };
}

/// Only four digits: never a full card number, a CVV or a PIN (the server refuses anything else).
bool validLastFour(String v) => v.trim().isEmpty || RegExp(r'^\d{4}$').hasMatch(v.trim());

// ---------------------------------------------------------------- what each screen offers

/// A wallet that can take instruments: never a credit card (a liability of its own), never an archived wallet.
bool takesInstruments(Wallet? wallet) => wallet != null && !wallet.isCreditCard && wallet.status != 'archived';

/// A wallet's own instruments: in use first (active, then inactive), then archived; by name within each.
List<PaymentInstrument> instrumentsOf(List<PaymentInstrument> list, int walletId) {
  const rank = {'active': 0, 'inactive': 1, 'archived': 2};
  return [for (final i in list) if (i.walletId == walletId) i]..sort((a, b) {
      final byStatus = (rank[a.status] ?? 3).compareTo(rank[b.status] ?? 3);
      return byStatus != 0 ? byStatus : a.name.compareTo(b.name);
    });
}

/// What a record's picker offers on a wallet: its active instruments, plus the record's own instrument when editing
/// (kept even if archived, made inactive or moved to another wallet since — its history stays).
List<PaymentInstrument> instrumentChoices(List<PaymentInstrument> list, Wallet? wallet, {int? keepId}) {
  if (wallet == null) return const [];
  final offered = takesInstruments(wallet) ? [for (final i in list) if (i.walletId == wallet.id && i.isActive) i] : <PaymentInstrument>[];
  final kept = keepId == null || offered.any((i) => i.id == keepId) ? null : list.where((i) => i.id == keepId).firstOrNull;
  return [?kept, ...offered];
}

/// The instrument kept when the wallet changes: only one of the new wallet's active instruments, else none.
int? instrumentAfterWalletChange(List<PaymentInstrument> list, int? instrumentId, int? walletId) {
  if (instrumentId == null) return null;
  final i = list.where((x) => x.id == instrumentId).firstOrNull;
  return i != null && i.walletId == walletId && i.isActive ? instrumentId : null;
}

/// One entry of the «دفعت من» / «استلمت في» list: a wallet, or one of its cards / apps (choosing the card chooses its
/// wallet with it). The balance changes in the wallet only.
typedef PayFrom = ({Wallet wallet, PaymentInstrument? instrument});

/// Each wallet, then the instruments a record on it can name (its active ones; an edit's own kept on its own wallet).
List<PayFrom> payFromChoices(List<Wallet> wallets, List<PaymentInstrument> instruments, {int? Function(int walletId)? keepId}) => [
      for (final w in wallets) ...[
        (wallet: w, instrument: null),
        for (final i in instrumentChoices(instruments, w, keepId: keepId?.call(w.id))) (wallet: w, instrument: i),
      ],
    ];

/// The list filter's choices: every instrument (archived ones too: their records stay), of one wallet when chosen.
List<PaymentInstrument> instrumentFilterOptions(List<PaymentInstrument> list, {int? walletId}) => [for (final i in list) if (walletId == null || i.walletId == walletId) i];

/// "Ahly card •••• 1234", with its state when it isn't active (`tr` translates the state's label).
String instrumentLabel(PaymentInstrument i, [String Function(String arabic) tr = _same]) => instrumentOptionLabel(i.option, tr);

/// The same label for a filter's choice.
String instrumentOptionLabel(InstrumentOption i, [String Function(String arabic) tr = _same]) {
  final name = i.lastFour == null || i.lastFour!.isEmpty ? i.name : '${i.name} •••• ${i.lastFour}';
  return i.status == 'active' ? name : '$name (${tr(instrumentStatusLabels[i.status] ?? i.status)})';
}

String _same(String s) => s;

/// What removing does, said before it happens (Arabic key and its arguments): one records were made with is
/// archived, never deleted; an unused one is deleted.
(String, List<Object>) removalMessage(PaymentInstrument i) => i.usageCount > 0
    ? ('«{0}» مستخدمة في {1} عملية، لذلك ستُؤرشف ولن تُحذف — تبقى ظاهرة في تلك العمليات ولا تُعرض في العمليات الجديدة.', [i.name, i.usageCount])
    : ('ستُحذف «{0}» نهائياً لأنها غير مستخدمة في أي عملية. لا يتغير أي رصيد.', [i.name]);

// ---------------------------------------------------------------- repositories

/// What removing did: deleted (unused), or archived (records were made with it; its history stays).
class InstrumentRemoval {
  const InstrumentRemoval({required this.deleted, this.instrument});

  final bool deleted;
  final PaymentInstrument? instrument;
}

abstract interface class InstrumentsRepository {
  /// Every instrument of the account, archived ones too (`GET /api/instruments?status=all`).
  Future<List<PaymentInstrument>> list();

  Future<PaymentInstrument> create(InstrumentInput input);

  /// Edit or relink to another wallet: records already made keep their own wallet.
  Future<PaymentInstrument> update(int id, InstrumentInput input);

  Future<PaymentInstrument> archive(int id);

  /// One records were made with is archived by the server instead (its history stays).
  Future<InstrumentRemoval> remove(int id);
}

class ApiInstrumentsRepository implements InstrumentsRepository {
  ApiInstrumentsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<PaymentInstrument>> list() => guardWrite(() async => [for (final j in (await _api.get('/instruments', query: {'status': 'all'}) as List).cast<Json>()) PaymentInstrument.fromJson(j)]);

  @override
  Future<PaymentInstrument> create(InstrumentInput input) => guardWrite(() async => PaymentInstrument.fromJson(await _api.post('/instruments', input.toJson()) as Json));

  @override
  Future<PaymentInstrument> update(int id, InstrumentInput input) => guardWrite(() async => PaymentInstrument.fromJson(await _api.patch('/instruments/$id', input.toJson()) as Json));

  @override
  Future<PaymentInstrument> archive(int id) => guardWrite(() async => PaymentInstrument.fromJson(await _api.patch('/instruments/$id', {'status': 'archived'}) as Json));

  @override
  Future<InstrumentRemoval> remove(int id) => guardWrite(() async {
        final j = await _api.delete('/instruments/$id') as Json;
        final instrument = j['instrument'] as Json?;
        return InstrumentRemoval(deleted: j['deleted'] as bool? ?? true, instrument: instrument == null ? null : PaymentInstrument.fromJson(instrument));
      });
}

/// No instruments (an account or a build without them): an empty list, every change refused.
class UnavailableInstrumentsRepository implements InstrumentsRepository {
  const UnavailableInstrumentsRepository();

  static const _unavailable = WriteFailure(message: 'هذه الخاصية غير متاحة حالياً');

  @override
  Future<List<PaymentInstrument>> list() async => const [];

  @override
  Future<PaymentInstrument> create(InstrumentInput input) async => throw _unavailable;

  @override
  Future<PaymentInstrument> update(int id, InstrumentInput input) async => throw _unavailable;

  @override
  Future<PaymentInstrument> archive(int id) async => throw _unavailable;

  @override
  Future<InstrumentRemoval> remove(int id) async => throw _unavailable;
}

/// DEMO: instruments in memory on the demo wallets, with the server's rules (never on a credit card or an archived
/// wallet, a name once per wallet, one in use archived when removed). Never contacts the API.
class DemoInstrumentsRepository implements InstrumentsRepository {
  DemoInstrumentsRepository({required this.wallets, List<PaymentInstrument>? seed, this.latency = const Duration(milliseconds: 200)}) : _items = {for (final i in seed ?? demoInstruments) i.id: i};

  /// The demo wallets (an instrument draws on one of them).
  final Future<List<Wallet>> Function() wallets;
  final Map<int, PaymentInstrument> _items;
  final Duration latency;
  int _nextId = 9000;

  /// Records made with each instrument (the demo writes count them).
  final usage = <int, int>{};

  /// A name, for the demo writes' saved records.
  String? nameOf(int? id) => id == null ? null : _items[id]?.name;

  PaymentInstrument? byId(int? id) => id == null ? null : _items[id];

  PaymentInstrument _counted(PaymentInstrument i) => PaymentInstrument(
        id: i.id,
        walletId: i.walletId,
        walletName: i.walletName,
        kind: i.kind,
        name: i.name,
        provider: i.provider,
        lastFour: i.lastFour,
        status: i.status,
        notes: i.notes,
        usageCount: i.usageCount + (usage[i.id] ?? 0),
        fee: i.fee,
      );

  Future<Wallet> _walletFor(InstrumentInput input) async {
    final wallet = (await wallets()).where((w) => w.id == input.walletId).firstOrNull;
    if (wallet == null) throw const WriteFailure(message: 'المحفظة المحددة غير موجودة', fields: {'walletId': 'المحفظة المحددة غير موجودة'});
    if (wallet.isCreditCard) throw WriteFailure(message: '«${wallet.name}» بطاقة ائتمان — حسابها التزام قائم بذاته ولا تُربط به وسائل دفع', fields: const {'walletId': 'بطاقة ائتمان'});
    if (input.status != 'archived' && wallet.status == 'archived') throw WriteFailure(message: 'المحفظة «${wallet.name}» مؤرشفة — أعد تفعيلها أو اختر محفظة أخرى');
    return wallet;
  }

  void _nameFree(InstrumentInput input, Wallet wallet, {int? except}) {
    if (input.status == 'archived') return;
    final taken = _items.values.any((i) => i.id != except && i.walletId == wallet.id && i.status != 'archived' && i.name.trim() == input.name.trim());
    if (taken) throw WriteFailure(message: 'توجد وسيلة دفع أخرى بنفس الاسم «${input.name.trim()}» على «${wallet.name}»', fields: {'name': 'توجد وسيلة دفع أخرى بنفس الاسم «${input.name.trim()}» على «${wallet.name}»'});
  }

  PaymentInstrument _from(int id, InstrumentInput input, Wallet wallet, {int usageCount = 0}) => PaymentInstrument(
        id: id,
        walletId: wallet.id,
        walletName: wallet.name,
        kind: input.kind,
        name: input.name.trim(),
        provider: input.provider.trim().isEmpty ? null : input.provider.trim(),
        lastFour: input.lastFour.trim().isEmpty ? null : input.lastFour.trim(),
        status: input.status,
        notes: input.notes.trim().isEmpty ? null : input.notes.trim(),
        usageCount: usageCount,
        fee: input.fee ?? const WalletFeeRule(),
      );

  @override
  Future<List<PaymentInstrument>> list() async {
    await Future<void>.delayed(latency);
    return [for (final i in _items.values) _counted(i)];
  }

  @override
  Future<PaymentInstrument> create(InstrumentInput input) async {
    await Future<void>.delayed(latency);
    final wallet = await _walletFor(input);
    _nameFree(input, wallet);
    final i = _from(++_nextId, input, wallet);
    _items[i.id] = i;
    return i;
  }

  @override
  Future<PaymentInstrument> update(int id, InstrumentInput input) async {
    await Future<void>.delayed(latency);
    final old = _items[id];
    if (old == null) throw const WriteFailure(message: 'وسيلة الدفع غير موجودة', code: 'NOT_FOUND');
    final wallet = await _walletFor(input);
    _nameFree(input, wallet, except: id);
    // Relinking moves only the instrument: records made with it keep their own wallet.
    final i = _from(id, input, wallet, usageCount: old.usageCount);
    _items[id] = i;
    return _counted(i);
  }

  @override
  Future<PaymentInstrument> archive(int id) async {
    final old = _items[id];
    if (old == null) throw const WriteFailure(message: 'وسيلة الدفع غير موجودة', code: 'NOT_FOUND');
    return update(id, InstrumentInput(walletId: old.walletId, kind: old.kind, name: old.name, provider: old.provider ?? '', lastFour: old.lastFour ?? '', status: 'archived', notes: old.notes ?? ''));
  }

  @override
  Future<InstrumentRemoval> remove(int id) async {
    final old = _items[id];
    if (old == null) throw const WriteFailure(message: 'وسيلة الدفع غير موجودة', code: 'NOT_FOUND');
    if (_counted(old).usageCount > 0) return InstrumentRemoval(deleted: false, instrument: await archive(id));
    await Future<void>.delayed(latency);
    _items.remove(id);
    return const InstrumentRemoval(deleted: true);
  }
}

/// The demo account's instruments: the bank account's debit card and banking app, and an old card archived.
const demoInstruments = [
  PaymentInstrument(id: 501, walletId: 2, walletName: 'البنك', kind: InstrumentKind.debitCard, name: 'كارت البنك', lastFour: '4821', usageCount: 3),
  PaymentInstrument(id: 502, walletId: 2, walletName: 'البنك', kind: InstrumentKind.bankingApp, name: 'تطبيق البنك'),
  PaymentInstrument(id: 503, walletId: 2, walletName: 'البنك', kind: InstrumentKind.debitCard, name: 'كارت قديم', lastFour: '1100', status: 'archived', usageCount: 2),
];
