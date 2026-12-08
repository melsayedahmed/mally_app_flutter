import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import 'wallets_repository.dart';

/// Merging a wallet into an account (P1·S9, as the web's features/consolidation and the server's P1·S8). An older
/// wallet that was really a way to reach another account's money becomes a payment instrument on that account. Its
/// history stays on it; its balance is closed by the user's own choice on the merge day (a transfer, an adjustment of
/// money recorded twice, or both); its settings for the future move to the account. The server works out the
/// preview and checks every rule again on confirmation; nothing here calculates a balance.

/// The settings that move to the account, with their Arabic labels (CONSOLIDATION_SETTING_LABELS).
const consolidationSettingLabels = {
  'recurring': 'عملية متكررة',
  'salary_schedule': 'جدول الراتب',
  'salary_deduction': 'استقطاع من الراتب',
  'association': 'الحساب الافتراضي للجمعية',
  'certificate_return_wallet': 'حساب عائد الشهادة',
  'certificate_maturity_wallet': 'حساب استحقاق الشهادة',
  'certificate_return': 'عائد شهادة متوقع',
  'debt_repayment_wallet': 'حساب سداد القرض',
  'goal': 'هدف مالي',
  'life_event': 'مناسبة',
  'payday_item': 'بند في خطة يوم القبض',
  'instrument': 'وسيلة دفع',
};

/// What stays behind (CONSOLIDATION_NOT_MOVING_LABELS).
const consolidationNotMovingLabels = {
  'fee_rule': 'قاعدة رسوم التحويل الخاصة بالمحفظة القديمة لا تنتقل؛ تُطبق قاعدة الحساب الأساسي',
  'conversion_settings': 'إعدادات تحويل العملة الخاصة بالمحفظة القديمة لا تنتقل',
  'savings_flag': 'علامة «محفظة ادخار» على المحفظة القديمة لا تنتقل',
};

/// Written in every preview (CONSOLIDATION_UNCHANGED).
const consolidationUnchanged = [
  'كل عمليات المحفظة القديمة تبقى عليها كما هي، ولا تنتقل',
  'الدخل والمصروفات والميزانيات لا تتغير',
  'كل الشهور والتقارير السابقة لا تتغير',
  'رصيد الحساب الأساسي قبل يوم الدمج لا يتغير',
];

const consolidationTreatmentMessages = {
  'negative_balance': 'رصيد المحفظة القديمة أقل من صفر؛ صفّرها بتحويل عادي أولًا أو اتركها كما هي',
  'sum_mismatch': 'مبلغ التحويل ومبلغ التسوية لازم مجموعهم يساوي رصيد المحفظة القديمة',
};

class ConsolidationSetting {
  const ConsolidationSetting({required this.key, required this.rowId, required this.name});

  factory ConsolidationSetting.fromJson(Json j) => ConsolidationSetting(key: j['key'] as String, rowId: j['rowId'] as int, name: j.str('name') ?? '');

  final String key;
  final int rowId;
  final String name;
}

/// "Recurring record: Netflix" (a salary schedule has no name of its own); [tr] translates the Arabic label.
String settingLine(ConsolidationSetting s, [String Function(String arabic) tr = _same]) {
  final label = tr(consolidationSettingLabels[s.key] ?? s.key);
  return s.name.isEmpty ? label : '$label: ${s.name}';
}

String _same(String s) => s;

class ConsolidationBlocker {
  const ConsolidationBlocker({required this.code, required this.message, this.field});

  factory ConsolidationBlocker.fromJson(Json j) => ConsolidationBlocker(code: j['code'] as String, message: j['message'] as String, field: j.str('field'));

  final String code;
  final String message;
  final String? field;
}

class ConsolidationDuplicate {
  const ConsolidationDuplicate({required this.kind, required this.date, required this.amount, this.description});

  final String kind;
  final DateTime date;
  final Money amount;
  final String? description;
}

/// The server's preview (ConsolidationPreview).
class ConsolidationPreview {
  const ConsolidationPreview({
    required this.sourceId,
    required this.sourceName,
    required this.sourceBalance,
    required this.movements,
    required this.firstDate,
    required this.lastDate,
    required this.targetId,
    required this.targetName,
    required this.targetBalance,
    required this.opening,
    required this.transfersWithTarget,
    required this.other,
    required this.duplicates,
    required this.transferAmount,
    required this.adjustmentAmount,
    required this.problem,
    required this.sourceAfter,
    required this.targetAfter,
    required this.netWorthChange,
    required this.bankDifference,
    required this.settings,
    required this.goalWarning,
    required this.notMoving,
    required this.instrumentName,
    required this.renameTo,
    required this.blockers,
    required this.previewHash,
  });

  factory ConsolidationPreview.fromJson(Json j) {
    final source = j.obj('source');
    final target = j.obj('target');
    final breakdown = j.obj('breakdown');
    final treatment = j.obj('treatment');
    final after = j.obj('after');
    final bank = j['bankCheck'] as Json?;
    return ConsolidationPreview(
      sourceId: source['id'] as int,
      sourceName: source['name'] as String,
      sourceBalance: source.money('balance'),
      movements: source['movements'] as int? ?? 0,
      firstDate: source.dayOrNull('firstDate'),
      lastDate: source.dayOrNull('lastDate'),
      targetId: target['id'] as int,
      targetName: target['name'] as String,
      targetBalance: target.money('balance'),
      opening: breakdown.money('opening'),
      transfersWithTarget: breakdown.money('transfersWithTarget'),
      other: breakdown.money('other'),
      duplicates: [for (final d in j.list('possibleDuplicates')) ConsolidationDuplicate(kind: d['kind'] as String, date: d.day('date'), amount: d.money('amount'), description: d.str('sourceDescription'))],
      transferAmount: treatment.money('transferAmount'),
      adjustmentAmount: treatment.money('adjustmentAmount'),
      problem: treatment.str('problem'),
      sourceAfter: after.money('sourceBalance'),
      targetAfter: after.money('targetBalance'),
      netWorthChange: after.money('netWorthChange'),
      bankDifference: bank?.moneyOrNull('difference'),
      settings: [for (final s in j.list('settings')) ConsolidationSetting.fromJson(s)],
      goalWarning: j['goalWarning'] as bool? ?? false,
      notMoving: [for (final n in (j['notMoving'] as List? ?? const [])) n as String],
      instrumentName: j.obj('instrument')['name'] as String,
      renameTo: j.str('renameTo'),
      blockers: [for (final b in j.list('blockers')) ConsolidationBlocker.fromJson(b)],
      previewHash: j['previewHash'] as String,
    );
  }

  final int sourceId;
  final String sourceName;
  final Money sourceBalance;
  final int movements;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final int targetId;
  final String targetName;
  final Money targetBalance;
  final Money opening;
  final Money transfersWithTarget;
  final Money other;
  final List<ConsolidationDuplicate> duplicates;
  final Money transferAmount;
  final Money adjustmentAmount;

  /// negative_balance · sum_mismatch · null.
  final String? problem;
  final Money sourceAfter;
  final Money targetAfter;
  final Money netWorthChange;
  final Money? bankDifference;
  final List<ConsolidationSetting> settings;
  final bool goalWarning;
  final List<String> notMoving;
  final String instrumentName;
  final String? renameTo;
  final List<ConsolidationBlocker> blockers;
  final String previewHash;

  bool get blocked => blockers.isNotEmpty;
}

/// A merge as recorded (WalletConsolidation).
class WalletConsolidation {
  const WalletConsolidation({
    required this.id,
    required this.sourceWalletId,
    required this.sourceWalletName,
    required this.targetWalletId,
    required this.targetWalletName,
    required this.instrumentName,
    required this.date,
    required this.transferAmount,
    required this.adjustmentAmount,
    required this.currency,
    this.undone = false,
  });

  factory WalletConsolidation.fromJson(Json j) => WalletConsolidation(
        id: j['id'] as int,
        sourceWalletId: j['sourceWalletId'] as int,
        sourceWalletName: j['sourceWalletName'] as String,
        targetWalletId: j['targetWalletId'] as int,
        targetWalletName: j['targetWalletName'] as String,
        instrumentName: j['instrumentName'] as String,
        date: j.day('date'),
        transferAmount: j.money('transferAmount'),
        adjustmentAmount: j.money('adjustmentAmount'),
        currency: j.str('currency') ?? 'EGP',
        undone: j['undoneAt'] != null,
      );

  final int id;
  final int sourceWalletId;
  final String sourceWalletName;
  final int targetWalletId;
  final String targetWalletName;
  final String instrumentName;
  final DateTime date;
  final Money transferAmount;
  final Money adjustmentAmount;
  final String currency;
  final bool undone;
}

class ConsolidationUndo {
  const ConsolidationUndo({required this.consolidation, required this.kept, required this.nameKept});

  final WalletConsolidation consolidation;

  /// Settings the user changed after the merge: left as they are.
  final List<ConsolidationSetting> kept;
  final bool nameKept;
}

/// The user's answer about the old wallet's balance.
enum TreatmentMode {
  transfer('فلوس حقيقية مش متسجلة في الحساب الأساسي', 'تحويل عادي بكل الرصيد للحساب الأساسي — صافي الأصول لا يتغير'),
  adjustment('نفس الفلوس متسجلة مرتين', 'تسوية دمج تصحح التكرار — صافي الأصول ينقص بقيمة الرصيد، والدخل والمصروف لا يتغيران'),
  split('جزء حقيقي وجزء مكرر', 'حدد مبلغ التحويل، والباقي تسوية');

  const TreatmentMode(this.title, this.hint);

  final String title;
  final String hint;
}

/// The two amounts the server expects ("1000.00", "700.00"); null when a split's transfer is not a valid part.
(String, String)? treatmentAmounts(TreatmentMode mode, Money balance, String splitTransfer) {
  String s(Money m) => m.value.toStringAsFixed(2);
  if (balance.isZero || mode == TreatmentMode.transfer) return (balance.isNegative ? '0.00' : s(balance), '0.00');
  if (mode == TreatmentMode.adjustment) return ('0.00', s(balance));
  final text = splitTransfer.trim();
  if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(text)) return null;
  final part = Money.parse(text);
  if (part > balance) return null;
  return (s(part), s(balance - part));
}

/// A wallet that can be merged into another: not a credit card, not archived.
bool canMergeFrom(Wallet? w) => w != null && !w.isCreditCard && w.status != 'archived';

/// Where it can be merged: an active account in the same currency, never a credit card or itself.
List<Wallet> mergeTargets(List<Wallet> wallets, Wallet? source) =>
    source == null ? const [] : [for (final w in wallets) if (w.id != source.id && w.status == 'active' && !w.isCreditCard && w.currency == source.currency) w];

/// The live merge an old wallet was merged by.
WalletConsolidation? mergedInto(List<WalletConsolidation> list, int walletId) => list.where((c) => c.sourceWalletId == walletId && !c.undone).firstOrNull;

/// The wallets merged into an account and still merged.
List<WalletConsolidation> mergedHere(List<WalletConsolidation> list, int walletId) => [for (final c in list) if (c.targetWalletId == walletId && !c.undone) c];

/// The request a preview and its confirmation send (ConsolidationRequest).
class ConsolidationRequest {
  const ConsolidationRequest({
    required this.sourceWalletId,
    required this.targetWalletId,
    required this.date,
    required this.transferAmount,
    required this.adjustmentAmount,
    required this.instrumentKind,
    this.instrumentName = '',
    this.lastFour = '',
    this.renameSource = false,
    this.bankBalance = '',
  });

  final int sourceWalletId;
  final int targetWalletId;
  final DateTime date;
  final String transferAmount;
  final String adjustmentAmount;

  /// The new instrument's kind (INSTRUMENT_KINDS api value).
  final String instrumentKind;
  final String instrumentName;
  final String lastFour;
  final bool renameSource;
  final String bankBalance;

  Json toJson() => {
        'sourceWalletId': sourceWalletId,
        'targetWalletId': targetWalletId,
        'date': isoDay(date),
        'transferAmount': transferAmount,
        'adjustmentAmount': adjustmentAmount,
        'instrument': {'kind': instrumentKind, 'name': instrumentName.trim(), 'lastFour': lastFour.trim()},
        'renameSource': renameSource,
        'bankBalance': bankBalance.trim().isEmpty ? null : bankBalance.trim(),
      };
}

abstract interface class ConsolidationsRepository {
  /// Every merge of the account (undone ones too).
  Future<List<WalletConsolidation>> list();

  /// Reads only.
  Future<ConsolidationPreview> preview(ConsolidationRequest request);

  Future<WalletConsolidation> confirm(ConsolidationRequest request, {required String previewHash, required String requestId});

  Future<ConsolidationUndo> undo(int id);
}

class ApiConsolidationsRepository implements ConsolidationsRepository {
  ApiConsolidationsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<WalletConsolidation>> list() => guardWrite(() async => [for (final j in (await _api.get('/wallets/consolidations') as List).cast<Json>()) WalletConsolidation.fromJson(j)]);

  @override
  Future<ConsolidationPreview> preview(ConsolidationRequest request) => guardWrite(() async => ConsolidationPreview.fromJson(await _api.post('/wallets/consolidations/preview', request.toJson()) as Json));

  @override
  Future<WalletConsolidation> confirm(ConsolidationRequest request, {required String previewHash, required String requestId}) => guardWrite(
        () async => WalletConsolidation.fromJson(await _api.post('/wallets/consolidations/confirm', {...request.toJson(), 'previewHash': previewHash, 'requestId': requestId}) as Json),
      );

  @override
  Future<ConsolidationUndo> undo(int id) => guardWrite(() async {
        final j = await _api.post('/wallets/consolidations/$id/undo') as Json;
        return ConsolidationUndo(
          consolidation: WalletConsolidation.fromJson(j.obj('consolidation')),
          kept: [for (final k in j.list('kept')) ConsolidationSetting.fromJson(k)],
          nameKept: j['nameKept'] as bool? ?? false,
        );
      });
}

/// No merges (an older server, or the demo): an empty list; a preview or a change is refused with a message.
class UnavailableConsolidationsRepository implements ConsolidationsRepository {
  const UnavailableConsolidationsRepository();

  static const _unavailable = WriteFailure(message: 'هذه الخاصية غير متاحة حالياً');

  @override
  Future<List<WalletConsolidation>> list() async => const [];

  @override
  Future<ConsolidationPreview> preview(ConsolidationRequest request) async => throw _unavailable;

  @override
  Future<WalletConsolidation> confirm(ConsolidationRequest request, {required String previewHash, required String requestId}) async => throw _unavailable;

  @override
  Future<ConsolidationUndo> undo(int id) async => throw _unavailable;
}
