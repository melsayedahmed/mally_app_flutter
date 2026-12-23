import 'package:decimal/decimal.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/payment_instruments.dart';
import '../wallets/wallets_repository.dart';
import 'demo_transactions.dart';
import 'transaction_json.dart';
import 'transaction_models.dart';

/// What an income or expense form sends (incomeCreateSchema / expenseCreateSchema and their updates).
class TxDraft {
  const TxDraft({required this.kind, required this.date, required this.amount, required this.walletId, required this.refId, this.description = '', this.notes = '', this.applyFee, this.tagIds = const [], this.instrumentId, this.subcategoryId, this.foreign, this.dropForeign = false});

  final TxKind kind;
  final DateTime date;

  /// The exact decimal typed ("350.50").
  final String amount;
  final int walletId;

  /// Income source or category.
  final int refId;
  final String description;
  final String notes;

  /// Expenses: apply the wallet's fee (the server works it out). Null: not sent.
  final bool? applyFee;

  /// Saved with a second call (`PUT …/:id/tags`).
  final List<int> tagIds;

  /// The payment instrument (P1·S7), of the record's own wallet: optional, never part of a figure.
  final int? instrumentId;

  /// Expenses: a subcategory of the category (optional).
  final int? subcategoryId;

  /// Expenses paid in another currency (server 0142): what was paid, its currency and the rate. [amount] is then
  /// its conversion (the server works it out again). [dropForeign]: an edit that takes it off.
  final ForeignPay? foreign;
  final bool dropForeign;

  /// A new record leaves out "none"; an edit sends it ([forEdit]), so none removes the one it had.
  Json toJson({bool forEdit = false}) => {
        'date': isoDay(date),
        'amount': amount,
        'walletId': walletId,
        (kind == TxKind.income ? 'incomeSourceId' : 'categoryId'): refId,
        'description': description.trim(),
        'notes': notes.trim(),
        if (kind == TxKind.expense && applyFee != null) 'applyFee': applyFee,
        if (instrumentId != null || forEdit) 'instrumentId': instrumentId,
        if (kind == TxKind.expense && (subcategoryId != null || forEdit)) 'subcategoryId': subcategoryId,
        if (kind == TxKind.expense && foreign != null) 'foreign': {'amount': foreign!.amount, 'currency': foreign!.currency, 'rate': foreign!.rate},
        if (kind == TxKind.expense && foreign == null && dropForeign) 'foreign': null,
      };
}

/// A purchase in another currency than its wallet's: what was paid ("20.00"), its currency and the bank's rate.
class ForeignPay {
  const ForeignPay({required this.amount, required this.currency, required this.rate});

  final String amount;
  final String currency;
  final String rate;
}

/// [amount] of [from] in [to] at [rate] (quoted for their [ratePair]), half-up to two decimals — the API's
/// convertAmount. Null while the amount or the rate isn't a positive number, or within one currency.
Money? convertForeign(String amount, String from, String to, String rate) {
  final a = Decimal.tryParse(amount.trim()), r = Decimal.tryParse(rate.trim());
  if (a == null || r == null || a <= Decimal.zero || r <= Decimal.zero || from == to) return null;
  final (base, _) = ratePair(from, to, accountCurrency: '');
  final v = base == from ? a * r : (a / r).toDecimal(scaleOnInfinitePrecision: 12);
  final m = Money.parse(v.round(scale: 2).toStringAsFixed(2));
  return m.isPositive ? m : null;
}

/// A transfer between wallets (TransferListItem).
class Transfer {
  const Transfer({
    required this.id,
    required this.date,
    required this.amount,
    required this.fromWalletId,
    required this.toWalletId,
    required this.fromWalletName,
    required this.toWalletName,
    required this.fromCurrency,
    required this.toCurrency,
    required this.notes,
    required this.feeAmount,
    required this.feePayer,
    required this.applyFee,
    required this.toAmount,
    required this.exchangeRate,
    required this.rateBase,
    required this.rateQuote,
    required this.createdAt,
    required this.updatedAt,
    this.fromInstrumentId,
    this.toInstrumentId,
    this.fromInstrumentName,
    this.toInstrumentName,
    this.consolidationId,
  });

  factory Transfer.fromJson(Json j) => Transfer(
        id: j['id'] as int,
        date: j.day('date'),
        amount: j.money('amount'),
        fromWalletId: j['fromWalletId'] as int,
        toWalletId: j['toWalletId'] as int,
        fromWalletName: j['fromWalletName'] as String? ?? '',
        toWalletName: j['toWalletName'] as String? ?? '',
        fromCurrency: j.str('fromCurrency') ?? 'EGP',
        toCurrency: j.str('toCurrency') ?? 'EGP',
        notes: j.str('notes'),
        feeAmount: j.money('feeAmount'),
        feePayer: j.str('feePayer'),
        applyFee: j['applyFee'] as bool? ?? true,
        toAmount: j.moneyOrNull('toAmount'),
        exchangeRate: j.str('exchangeRate'),
        rateBase: j.str('rateBase'),
        rateQuote: j.str('rateQuote'),
        createdAt: j.time('createdAt'),
        updatedAt: j.time('updatedAt'),
        fromInstrumentId: j['fromInstrumentId'] as int?,
        toInstrumentId: j['toInstrumentId'] as int?,
        fromInstrumentName: j.str('fromInstrumentName'),
        toInstrumentName: j.str('toInstrumentName'),
        consolidationId: j['consolidationId'] as int?,
      );

  final int id;
  final DateTime date;
  final Money amount;
  final int fromWalletId;
  final int toWalletId;
  final String fromWalletName;
  final String toWalletName;
  final String fromCurrency;
  final String toCurrency;
  final String? notes;

  /// Worked out by the server from the source wallet's rule.
  final Money feeAmount;

  /// source · destination (null: no fee).
  final String? feePayer;
  final bool applyFee;

  /// A conversion: what reached the destination, in its currency.
  final Money? toAmount;
  final String? exchangeRate;
  final String? rateBase;
  final String? rateQuote;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Each side's payment instrument (P1·S7), each of its own wallet; null without one.
  final int? fromInstrumentId;
  final int? toInstrumentId;
  final String? fromInstrumentName;
  final String? toInstrumentName;

  /// Made by merging a wallet into an account (P1·S8): changed or removed only by undoing the merge.
  final int? consolidationId;

  bool get isConversion => fromCurrency != toCurrency;
}

/// What a transfer form sends (transferCreateSchema / transferUpdateSchema).
class TransferDraft {
  const TransferDraft({required this.date, required this.amount, required this.fromWalletId, required this.toWalletId, this.notes = '', this.applyFee = true, this.exchangeRate, this.fromInstrumentId, this.toInstrumentId});

  final DateTime date;
  final String amount;
  final int fromWalletId;
  final int toWalletId;
  final String notes;

  /// Omitted by the API = true; false skips the source wallet's fee for this transfer only.
  final bool applyFee;

  /// Two currencies: the rate typed for this transfer (quoted as [ratePair]), sent as a 'custom' rate.
  final String? exchangeRate;

  /// Each side's payment instrument (P1·S7): the source's of the source wallet, the destination's of the destination.
  final int? fromInstrumentId;
  final int? toInstrumentId;

  /// A new transfer leaves out "none"; an edit sends it ([forEdit]), so none removes the one it had.
  Json toJson({bool forEdit = false}) => {
        'date': isoDay(date),
        'amount': amount,
        'fromWalletId': fromWalletId,
        'toWalletId': toWalletId,
        'notes': notes.trim(),
        'applyFee': applyFee,
        if (exchangeRate != null) ...{'exchangeRate': exchangeRate, 'rateSide': 'custom'},
        if (fromInstrumentId != null || forEdit) 'fromInstrumentId': fromInstrumentId,
        if (toInstrumentId != null || forEdit) 'toInstrumentId': toInstrumentId,
      };
}

/// How a rate between two currencies is quoted (the API's ratePair): the
/// currency earlier in the market order is the base (USD/EGP, not EGP/USD).
(String base, String quote) ratePair(String a, String b, {String accountCurrency = 'EGP'}) {
  const priority = ['EUR', 'GBP', 'AUD', 'NZD', 'USD', 'CAD', 'CHF'];
  final ia = priority.indexOf(a);
  final ib = priority.indexOf(b);
  final aFirst = ia != -1 || ib != -1 ? ia != -1 && (ib == -1 || ia < ib) : (accountCurrency == b ? true : (accountCurrency == a ? false : a.compareTo(b) < 0));
  return aFirst ? (a, b) : (b, a);
}

/// Recording, changing and deleting income, expenses and transfers. Nothing
/// is applied on the phone before the server confirms it; every create carries
/// a requestId so a retried save is never recorded twice.
abstract interface class TransactionWrites {
  Future<TxRecord> createTx(TxDraft draft, {required String requestId});

  Future<TxRecord> updateTx(int id, TxDraft draft);

  Future<void> deleteTx(TxKind kind, int id);

  Future<List<TagRef>> setTags(TxKind kind, int id, List<int> tagIds);

  Future<TagRef> createTag(String name, TagColor color);

  Future<Transfer> getTransfer(int id);

  Future<Transfer> createTransfer(TransferDraft draft, {required String requestId});

  Future<Transfer> updateTransfer(int id, TransferDraft draft);

  Future<void> deleteTransfer(int id);
}

class ApiTransactionWrites implements TransactionWrites {
  ApiTransactionWrites(this._api);

  final ApiClient _api;

  @override
  Future<TxRecord> createTx(TxDraft d, {required String requestId}) => guardWrite(() async {
        final record = txRecordFromJson(d.kind, await _api.post('/${d.kind.path}', {...d.toJson(), 'requestId': requestId}) as Json);
        if (d.tagIds.isEmpty) return record;
        await _api.put('/${d.kind.path}/${record.id}/tags', {'tagIds': d.tagIds});
        return txRecordFromJson(d.kind, await _api.get('/${d.kind.path}/${record.id}') as Json);
      });

  @override
  Future<TxRecord> updateTx(int id, TxDraft d) => guardWrite(() async {
        await _api.patch('/${d.kind.path}/$id', d.toJson(forEdit: true));
        await _api.put('/${d.kind.path}/$id/tags', {'tagIds': d.tagIds});
        return txRecordFromJson(d.kind, await _api.get('/${d.kind.path}/$id') as Json);
      });

  @override
  Future<void> deleteTx(TxKind kind, int id) => guardWrite(() => _api.delete('/${kind.path}/$id'));

  @override
  Future<List<TagRef>> setTags(TxKind kind, int id, List<int> tagIds) => guardWrite(() async {
        final data = await _api.put('/${kind.path}/$id/tags', {'tagIds': tagIds});
        final list = data is List ? data : (data as Json)['tags'] as List? ?? const [];
        return [for (final t in list.cast<Json>()) tagFromJson(t)];
      });

  @override
  Future<TagRef> createTag(String name, TagColor color) => guardWrite(() async {
        final data = await _api.post('/transaction-tags', {'name': name.trim(), 'color': color.name});
        // The API answers with the account's whole tag list: the new one is found by its name.
        if (data is List) return tagFromJson(data.cast<Json>().lastWhere((t) => t['name'] == name.trim()));
        return tagFromJson(data as Json);
      });

  @override
  Future<Transfer> getTransfer(int id) => guardWrite(() async => Transfer.fromJson(await _api.get('/transfers/$id') as Json));

  @override
  Future<Transfer> createTransfer(TransferDraft d, {required String requestId}) => guardWrite(() async => Transfer.fromJson(await _api.post('/transfers', {...d.toJson(), 'requestId': requestId}) as Json));

  @override
  Future<Transfer> updateTransfer(int id, TransferDraft d) => guardWrite(() async {
        final body = d.toJson(forEdit: true);
        if (d.exchangeRate == null) body.remove('rateSide');
        return Transfer.fromJson(await _api.patch('/transfers/$id', body) as Json);
      });

  @override
  Future<void> deleteTransfer(int id) => guardWrite(() => _api.delete('/transfers/$id'));
}

/// DEMO: saves into the demo months in memory (the lists then show it); never contacts the API.
class DemoTransactionWrites implements TransactionWrites {
  DemoTransactionWrites(this._data, {this.wallets = const {1: 'كاش', 2: 'البنك', 3: 'إنستاباي'}, this.refs = const {}, this.instruments});

  final DemoMonthSource _data;
  final Map<int, String> wallets;

  /// The demo instruments: a record's instrument is checked as the server checks it (the account's own, active,
  /// of the record's own wallet), and named on the saved record.
  final DemoInstrumentsRepository? instruments;

  /// The server's refusal of an instrument that isn't of the wallet, or isn't active.
  void _checkInstrument(int? id, int walletId, String field) {
    if (id == null) return;
    final i = instruments?.byId(id);
    if (i == null) throw WriteFailure(message: 'وسيلة الدفع المحددة غير موجودة', fields: {field: 'وسيلة الدفع المحددة غير موجودة'});
    if (i.walletId != walletId) {
      final message = 'وسيلة الدفع «${i.name}» مربوطة بـ«${i.walletName}» وليست بـ«${wallets[walletId] ?? ''}» — اختر وسيلة من نفس المحفظة أو أزلها';
      throw WriteFailure(message: message, fields: {field: message});
    }
    if (!i.isActive) {
      final message = 'وسيلة الدفع «${i.name}» ${i.status == 'archived' ? 'مؤرشفة' : 'غير نشطة'} — فعّلها أو اختر وسيلة أخرى';
      throw WriteFailure(message: message, fields: {field: message});
    }
  }

  void _use(int? id) {
    if (id != null && instruments != null) instruments!.usage[id] = (instruments!.usage[id] ?? 0) + 1;
  }

  /// Income source / category names (and colours) by kind and id, for the saved record's labels.
  final Map<TxKind, Map<int, (String, int?)>> refs;
  int _nextId = 900000;
  final _seen = <String, TxRecord>{};
  final _transfers = <int, Transfer>{};

  Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 450));

  TxRecord _record(TxDraft d, int id, {DateTime? created, List<TagRef> tags = const []}) {
    final now = DateTime.now();
    final ref = refs[d.kind]?[d.refId];
    return TxRecord(
      kind: d.kind,
      id: id,
      date: d.date,
      amount: Money.parse(d.amount),
      walletId: d.walletId,
      walletName: wallets[d.walletId] ?? '',
      currency: 'EGP',
      refId: d.refId,
      refName: ref?.$1 ?? '',
      refColor: ref?.$2,
      description: d.description.trim().isEmpty ? null : d.description.trim(),
      notes: d.notes.trim().isEmpty ? null : d.notes.trim(),
      tags: tags,
      linkedTo: null,
      createdAt: created ?? now,
      updatedAt: now,
      instrumentId: d.instrumentId,
      instrumentName: instruments?.nameOf(d.instrumentId),
      instrumentKind: instruments?.byId(d.instrumentId)?.kind.api,
      originalAmount: d.foreign == null ? null : Money.parse(d.foreign!.amount),
      originalCurrency: d.foreign?.currency,
      originalRate: d.foreign?.rate,
    );
  }

  LedgerMovement _movement(TxRecord r) => LedgerMovement(
        kind: r.kind == TxKind.income ? MovementKind.income : MovementKind.expense,
        sourceId: r.id,
        walletId: r.walletId,
        walletName: r.walletName,
        currency: r.currency,
        date: r.date,
        amount: r.amount,
        description: r.description ?? r.notes,
        createdAt: r.createdAt,
        instrumentName: r.instrumentName,
      );

  void _place(TxRecord r) {
    final m = _data.month(r.date.year, r.date.month);
    m.records.add(r);
    m.ledger
      ..add(_movement(r))
      ..sort((a, b) => b.date.compareTo(a.date) != 0 ? b.date.compareTo(a.date) : b.createdAt.compareTo(a.createdAt));
  }

  TxRecord? _find(TxKind kind, int id) {
    for (final m in _data.months) {
      for (final r in m.records) {
        if (r.kind == kind && r.id == id) return r;
      }
    }
    return null;
  }

  TxRecord? _remove(TxKind kind, int id) {
    for (final m in _data.months) {
      final i = m.records.indexWhere((r) => r.kind == kind && r.id == id);
      if (i >= 0) {
        final r = m.records.removeAt(i);
        m.ledger.removeWhere((e) => e.sourceId == id && (e.kind == MovementKind.income || e.kind == MovementKind.expense));
        return r;
      }
    }
    return null;
  }

  @override
  Future<TxRecord> createTx(TxDraft d, {required String requestId}) async {
    await _wait();
    // The same requestId again (a retried save) returns the first record, as the server does.
    final seen = _seen[requestId];
    if (seen != null) return seen;
    _checkInstrument(d.instrumentId, d.walletId, 'instrumentId');
    final r = _record(d, ++_nextId);
    _place(r);
    _use(d.instrumentId);
    return _seen[requestId] = r;
  }

  @override
  Future<TxRecord> updateTx(int id, TxDraft d) async {
    await _wait();
    final kept = _find(d.kind, id);
    // As the server: checked only when the instrument or the wallet changes (an older choice stays on its record).
    if (d.instrumentId != null && (d.instrumentId != kept?.instrumentId || d.walletId != kept?.walletId)) _checkInstrument(d.instrumentId, d.walletId, 'instrumentId');
    final old = _remove(d.kind, id);
    if (old?.linkedTo != null) throw const WriteFailure(message: 'هذه العملية مرتبطة بوحدة أخرى وتُدار من هناك', code: 'LINKED_RECORD');
    final r = _record(d, id, created: old?.createdAt);
    _place(r);
    return r;
  }

  @override
  Future<void> deleteTx(TxKind kind, int id) async {
    await _wait();
    _remove(kind, id);
  }

  @override
  Future<List<TagRef>> setTags(TxKind kind, int id, List<int> tagIds) async => const [];

  @override
  Future<TagRef> createTag(String name, TagColor color) async => TagRef(id: ++_nextId, name: name.trim(), color: color);

  Transfer _transfer(TransferDraft d, int id, {DateTime? created}) => Transfer(
        id: id,
        date: d.date,
        amount: Money.parse(d.amount),
        fromWalletId: d.fromWalletId,
        toWalletId: d.toWalletId,
        fromWalletName: wallets[d.fromWalletId] ?? '',
        toWalletName: wallets[d.toWalletId] ?? '',
        fromCurrency: 'EGP',
        toCurrency: 'EGP',
        notes: d.notes.trim().isEmpty ? null : d.notes.trim(),
        feeAmount: Money.zero,
        feePayer: null,
        applyFee: d.applyFee,
        toAmount: null,
        exchangeRate: null,
        rateBase: null,
        rateQuote: null,
        createdAt: created ?? DateTime.now(),
        updatedAt: DateTime.now(),
        fromInstrumentId: d.fromInstrumentId,
        toInstrumentId: d.toInstrumentId,
        fromInstrumentName: instruments?.nameOf(d.fromInstrumentId),
        toInstrumentName: instruments?.nameOf(d.toInstrumentId),
      );

  void _placeTransfer(Transfer t) {
    final m = _data.month(t.date.year, t.date.month);
    for (final (kind, wallet, name, instrument) in [(MovementKind.transferOut, t.fromWalletId, t.fromWalletName, t.fromInstrumentName), (MovementKind.transferIn, t.toWalletId, t.toWalletName, t.toInstrumentName)]) {
      m.ledger.add(LedgerMovement(kind: kind, sourceId: t.id, walletId: wallet, walletName: name, currency: 'EGP', date: t.date, amount: t.amount, description: t.notes, createdAt: t.createdAt, instrumentName: instrument));
    }
    m.ledger.sort((a, b) => b.date.compareTo(a.date) != 0 ? b.date.compareTo(a.date) : b.createdAt.compareTo(a.createdAt));
    _transfers[t.id] = t;
  }

  void _removeTransfer(int id) {
    for (final m in _data.months) {
      m.ledger.removeWhere((e) => e.sourceId == id && (e.kind == MovementKind.transferIn || e.kind == MovementKind.transferOut));
    }
    _transfers.remove(id);
  }

  @override
  Future<Transfer> getTransfer(int id) async {
    await _wait();
    final t = _transfers[id];
    if (t != null) return t;
    for (final m in _data.months) {
      final out = m.ledger.where((e) => e.sourceId == id && e.kind == MovementKind.transferOut).firstOrNull;
      final inn = m.ledger.where((e) => e.sourceId == id && e.kind == MovementKind.transferIn).firstOrNull;
      if (out != null && inn != null) {
        return Transfer(
          id: id,
          date: out.date,
          amount: out.amount,
          fromWalletId: out.walletId,
          toWalletId: inn.walletId,
          fromWalletName: out.walletName,
          toWalletName: inn.walletName,
          fromCurrency: out.currency,
          toCurrency: inn.currency,
          notes: out.description,
          feeAmount: out.transferFee ?? Money.zero,
          feePayer: out.transferFeePayer?.name,
          applyFee: out.transferFee != null,
          toAmount: null,
          exchangeRate: null,
          rateBase: null,
          rateQuote: null,
          createdAt: out.createdAt,
          updatedAt: out.createdAt,
        );
      }
    }
    throw const WriteFailure(message: 'السجل غير موجود — ربما حُذف', code: 'NOT_FOUND');
  }

  @override
  Future<Transfer> createTransfer(TransferDraft d, {required String requestId}) async {
    await _wait();
    if (d.fromWalletId == d.toWalletId) throw const WriteFailure(message: 'لا يمكن التحويل إلى نفس المحفظة', fields: {'toWalletId': 'لا يمكن التحويل إلى نفس المحفظة'});
    // Each side's instrument of its own wallet, each checked on its own.
    _checkInstrument(d.fromInstrumentId, d.fromWalletId, 'fromInstrumentId');
    _checkInstrument(d.toInstrumentId, d.toWalletId, 'toInstrumentId');
    final t = _transfer(d, ++_nextId);
    _placeTransfer(t);
    return t;
  }

  @override
  Future<Transfer> updateTransfer(int id, TransferDraft d) async {
    await _wait();
    final old = _transfers[id];
    if (d.fromInstrumentId != null && (d.fromInstrumentId != old?.fromInstrumentId || d.fromWalletId != old?.fromWalletId)) _checkInstrument(d.fromInstrumentId, d.fromWalletId, 'fromInstrumentId');
    if (d.toInstrumentId != null && (d.toInstrumentId != old?.toInstrumentId || d.toWalletId != old?.toWalletId)) _checkInstrument(d.toInstrumentId, d.toWalletId, 'toInstrumentId');
    _removeTransfer(id);
    final t = _transfer(d, id, created: old?.createdAt);
    _placeTransfer(t);
    return t;
  }

  @override
  Future<void> deleteTransfer(int id) async {
    await _wait();
    _removeTransfer(id);
  }
}

/// The demo months the demo writes add to.
abstract interface class DemoMonthSource {
  DemoMonth month(int year, int month);

  Iterable<DemoMonth> get months;
}
