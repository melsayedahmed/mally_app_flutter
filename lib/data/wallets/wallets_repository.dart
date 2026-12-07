import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../transactions/transaction_json.dart';
import '../transactions/transaction_models.dart';

/// Wallet types (WALLET_TYPES) with their Arabic labels.
enum WalletType {
  cash('cash', 'نقدي'),
  bank('bank', 'حساب بنكي'),
  eWallet('e_wallet', 'محفظة إلكترونية'),
  card('card', 'بطاقة'),
  other('other', 'أخرى');

  const WalletType(this.api, this.label);

  final String api;
  final String label;

  static WalletType fromApi(String? v) => values.firstWhere((t) => t.api == v, orElse: () => WalletType.other);
}

/// A wallet with its current balance (`GET /api/wallets` — WalletListItem).
/// The balance is the server's: opening balance + every movement, worked out at read time.
class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    required this.status,
    required this.color,
    required this.balance,
    required this.openingBalance,
    required this.openingDate,
    this.notes,
    this.isSavings = false,
    this.isCreditCard = false,
    this.usageCount = 0,
    this.fee = const WalletFeeRule(),
  });

  factory Wallet.fromJson(Json j) => Wallet(
        id: j['id'] as int,
        name: j['name'] as String,
        type: WalletType.fromApi(j.str('type')),
        currency: j.str('currency') ?? 'EGP',
        status: j.str('status') ?? 'active',
        color: j.colorOrNull('color') ?? 0xFF0F766E,
        balance: (j['balance'] as Json?)?.money('balance') ?? Money.zero,
        openingBalance: j.money('openingBalance'),
        openingDate: j.day('openingDate'),
        notes: j.str('notes'),
        isSavings: j['isSavings'] as bool? ?? false,
        isCreditCard: j['isCreditCard'] as bool? ?? false,
        usageCount: j['usageCount'] as int? ?? 0,
        fee: WalletFeeRule.fromJson(j),
      );

  final int id;
  final String name;
  final WalletType type;
  final String currency;

  /// active · inactive · archived
  final String status;
  final int color;
  final Money balance;
  final Money openingBalance;
  final DateTime openingDate;
  final String? notes;
  final bool isSavings;

  /// A credit card's ledger: a liability, never added to the wallets' total.
  final bool isCreditCard;

  /// Records using it (a wallet with records can't change currency; deleting archives it).
  final int usageCount;
  final WalletFeeRule fee;

  bool get isActive => status == 'active';
}

/// The server's opening-balance messages (packages/shared validation/schemas.ts).
const openingBalanceNegativeMessage = 'الرصيد الافتتاحي لا يمكن أن يكون سالباً إلا لبطاقات الائتمان';
const openingBalanceTypeMessage = 'لا يمكن تغيير نوع محفظة رصيدها الافتتاحي سالب — اجعل الرصيد الافتتاحي صفراً أو أكثر أولاً';

/// The opening-balance rule (shared openingBalanceProblem, ported): null when allowed, else `negative` or
/// `type_change`. Only a credit card's ledger (its card link, `isCreditCard`, never the wallet type) may start
/// below zero. A wallet kept from before the rule with a negative opening balance keeps it unchanged: it may
/// become zero or more, never another negative value, and stays of type «بطاقة» while it is negative.
/// `previous`: the stored opening balance when editing (null when adding).
String? openingBalanceProblem({required Money openingBalance, required WalletType type, required bool isCreditCard, Money? previous}) {
  if (isCreditCard || !openingBalance.isNegative) return null;
  if (previous != null && previous == openingBalance) return type == WalletType.card ? null : 'type_change';
  return 'negative';
}

/// The types the wallet form offers: «بطاقة» only to a wallet that already has it (a credit card is added from the
/// cards page; the server still accepts the type for older clients and imports).
List<WalletType> walletTypeChoices(Wallet? editing) => [
      for (final t in WalletType.values)
        if (t != WalletType.card || editing?.type == WalletType.card) t,
    ];

/// Whether the form offers a negative opening balance: a credit card's ledger, or a wallet that already has one
/// (so it can keep it or clear it). A new wallet never starts below zero.
bool offersNegativeOpening(Wallet? editing) => editing != null && (editing.isCreditCard || editing.openingBalance.isNegative);

/// The wallet's transfer fee rule, kept as the API's strings (the server works fees out).
class WalletFeeRule {
  const WalletFeeRule({this.enabled = false, this.method, this.fixed, this.percent, this.perUnit, this.unitAmount, this.unitRounding = 'proportional', this.min, this.max, this.payer = 'source'});

  factory WalletFeeRule.fromJson(Json j) => WalletFeeRule(
        enabled: j['transferFeeEnabled'] as bool? ?? false,
        method: j.str('transferFeeMethod'),
        fixed: j.str('transferFeeFixed'),
        percent: j.str('transferFeePercent'),
        perUnit: j.str('transferFeePerUnit'),
        unitAmount: j.str('transferFeeUnitAmount'),
        unitRounding: j.str('transferFeeUnitRounding') ?? 'proportional',
        min: j.str('transferFeeMin'),
        max: j.str('transferFeeMax'),
        payer: j.str('transferFeePayer') ?? 'source',
      );

  final bool enabled;

  /// fixed · percentage · per_unit
  final String? method;
  final String? fixed;
  final String? percent;
  final String? perUnit;
  final String? unitAmount;
  final String unitRounding;
  final String? min;
  final String? max;

  /// source · destination
  final String payer;

  Json toJson() => {
        'transferFeeEnabled': enabled,
        'transferFeeMethod': enabled ? method : null,
        'transferFeeFixed': enabled ? fixed : null,
        'transferFeePercent': enabled ? percent : null,
        'transferFeePerUnit': enabled ? perUnit : null,
        'transferFeeUnitAmount': enabled ? unitAmount : null,
        'transferFeeUnitRounding': unitRounding,
        'transferFeeMin': enabled ? min : null,
        'transferFeeMax': enabled ? max : null,
        'transferFeePayer': payer,
      };
}

/// One line of a wallet statement: a movement with the balance after it.
class StatementLine {
  const StatementLine({required this.movement, required this.signedAmount, required this.balanceAfter, this.counterpart});

  /// [LedgerMovement.description] holds the record's notes.
  final LedgerMovement movement;

  /// The other side: the category, the income source, the other wallet, the person…
  final String? counterpart;
  final Money signedAmount;
  final Money balanceAfter;
}

/// A wallet's month (كشف حساب): carried forward, the movements with their running balance, the closing balance.
class WalletStatement {
  const WalletStatement({required this.wallet, required this.carriedForward, required this.lines, required this.inflow, required this.outflow, required this.closingBalance});

  final Wallet wallet;
  final Money carriedForward;

  /// Oldest first, as the server builds the running balance.
  final List<StatementLine> lines;
  final Money inflow;
  final Money outflow;
  final Money closingBalance;
}

/// What a wallet form sends (walletCreateSchema / walletUpdateSchema).
class WalletInput {
  const WalletInput({required this.name, required this.type, required this.openingBalance, required this.openingDate, required this.color, this.currency, this.notes, this.isSavings = false, this.status = 'active', this.fee = const WalletFeeRule()});

  final String name;
  final WalletType type;

  /// Signed decimal string ("-250.00" for an overdrawn start).
  final String openingBalance;
  final DateTime openingDate;
  final int color;
  final String? currency;
  final String? notes;
  final bool isSavings;
  final String status;
  final WalletFeeRule fee;

  Json toJson() => {
        'name': name.trim(),
        'type': type.api,
        'openingBalance': openingBalance,
        'openingDate': isoDay(openingDate),
        'color': colorHex(color),
        'notes': (notes ?? '').trim(),
        'isSavings': isSavings,
        'status': status,
        'currency': ?currency,
        ...fee.toJson(),
      };
}

/// A refused write: the server's message (Arabic key) and per-field messages.
class WriteFailure implements Exception {
  const WriteFailure({required this.message, this.fields = const {}, this.code, this.rule});

  factory WriteFailure.fromApi(ApiException e) => WriteFailure(message: e.message, fields: e.fields, code: e.code, rule: e.rule);

  final String message;
  final Map<String, String> fields;
  final String? code;

  /// The business rule refused (BUSINESS_RULE): DUPLICATE, PLAN_LIMIT…
  final String? rule;

  @override
  String toString() => 'WriteFailure(${code ?? ''}${rule == null ? '' : '/$rule'}): $message${fields.isEmpty ? '' : ' $fields'}';
}

Future<T> guardWrite<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on ApiException catch (e) {
    throw WriteFailure.fromApi(e);
  }
}

abstract interface class WalletsRepository {
  /// Every wallet (active first, then the rest), with balances.
  Future<List<Wallet>> list();

  Future<WalletStatement> statement(int id, {required int year, required int month});

  Future<Wallet> create(WalletInput input);

  Future<Wallet> update(int id, WalletInput input);

  /// A wallet with records is archived by the server instead (its history stays).
  Future<void> delete(int id);
}

class ApiWalletsRepository implements WalletsRepository {
  ApiWalletsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Wallet>> list() => guardWrite(() async => [for (final w in (await _api.get('/wallets') as List).cast<Json>()) Wallet.fromJson(w)]);

  @override
  Future<WalletStatement> statement(int id, {required int year, required int month}) => guardWrite(() async {
        final j = await _api.get('/wallets/$id/statement', query: {'year': year, 'month': month}) as Json;
        final s = j.obj('statement');
        return WalletStatement(
          wallet: Wallet.fromJson(j.obj('wallet')),
          carriedForward: s.money('carriedForward'),
          lines: [
            for (final e in s.list('entries'))
              StatementLine(
                movement: ledgerMovementFromJson({...e, 'walletId': id, 'walletName': j.obj('wallet')['name'], 'currency': j.obj('wallet')['currency'], 'description': e['notes']}),
                counterpart: e.str('counterpart'),
                signedAmount: e.money('signedAmount'),
                balanceAfter: e.money('balanceAfter'),
              ),
          ],
          inflow: s.money('inflow'),
          outflow: s.money('outflow'),
          closingBalance: s.money('closingBalance'),
        );
      });

  @override
  Future<Wallet> create(WalletInput input) => guardWrite(() async => Wallet.fromJson(await _api.post('/wallets', input.toJson()) as Json));

  @override
  Future<Wallet> update(int id, WalletInput input) => guardWrite(() async => Wallet.fromJson(await _api.patch('/wallets/$id', input.toJson()..remove(input.currency == null ? 'currency' : '')) as Json));

  @override
  Future<void> delete(int id) => guardWrite(() => _api.delete('/wallets/$id'));
}
