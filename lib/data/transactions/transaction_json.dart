import '../../core/api/json.dart';
import 'transaction_models.dart';

/// The API's JSON → the transaction models (IncomeListItem / ExpenseListItem,
/// TransactionPage, LedgerEntry, master data). Field names as the API sends them.

TagRef tagFromJson(Json j) => TagRef(id: j['id'] as int, name: j['name'] as String, color: TagColor.values.asNameMap()[j['color']] ?? TagColor.slate);

TxLink? _link(String? v) => switch (v) {
      'association' => TxLink.association,
      'certificate' => TxLink.certificate,
      'freelance' => TxLink.freelance,
      'transfer' => TxLink.transfer,
      'expense_fee' => TxLink.expenseFee,
      'installment_plan' => TxLink.installmentPlan,
      'debt' => TxLink.debt,
      'asset' => TxLink.asset,
      _ => null,
    };

TxRecord txRecordFromJson(TxKind kind, Json j) {
  final income = kind == TxKind.income;
  return TxRecord(
    kind: kind,
    id: j['id'] as int,
    date: j.day('date'),
    amount: j.money('amount'),
    walletId: j['walletId'] as int,
    walletName: j['walletName'] as String,
    currency: j['currency'] as String? ?? 'EGP',
    refId: (income ? j['incomeSourceId'] : j['categoryId']) as int,
    refName: (income ? j['incomeSourceName'] : j['categoryName']) as String,
    refColor: income ? null : j.colorOrNull('categoryColor'),
    description: j.str('description'),
    notes: j.str('notes'),
    tags: [for (final t in j.list('tags')) tagFromJson(t)],
    linkedTo: _link(j.str('linkedTo')),
    createdAt: j.time('createdAt'),
    updatedAt: j.time('updatedAt'),
    feeAmount: income ? null : j.moneyOrNull('feeAmount'),
    parentAmount: income ? null : j.moneyOrNull('parentAmount'),
    transferAmount: income ? null : j.moneyOrNull('transferAmount'),
    outgoingTotal: income ? null : j.moneyOrNull('outgoingTotal'),
    instrumentId: j['instrumentId'] as int?,
    instrumentName: j.str('instrumentName'),
    instrumentKind: j.str('instrumentKind'),
    subcategoryId: income ? null : j['subcategoryId'] as int?,
    subcategoryName: income ? null : j.str('subcategoryName'),
    originalAmount: income ? null : j.moneyOrNull('originalAmount'),
    originalCurrency: income ? null : j.str('originalCurrency')?.trim(),
    originalRate: income ? null : j.str('originalRate'),
  );
}

TxPage txPageFromJson(TxKind kind, Json j) => TxPage(
      items: [for (final r in j.list('items')) txRecordFromJson(kind, r)],
      total: j['total'] as int,
      totals: [for (final t in j.list('totals')) CurrencyAmount(currency: t['currency'] as String, amount: t.money('amount'), count: t['count'] as int? ?? 0)],
      page: j['page'] as int,
      pageSize: j['pageSize'] as int,
    );

LedgerMovement ledgerMovementFromJson(Json j) => LedgerMovement(
      kind: MovementKind.fromApi(j['kind'] as String?),
      serverKind: j['kind'] as String?,
      sourceId: j['sourceId'] as int,
      walletId: j['walletId'] as int,
      walletName: j['walletName'] as String,
      currency: j['currency'] as String? ?? 'EGP',
      date: j.day('date'),
      amount: j.money('amount'),
      description: j.str('description'),
      createdAt: j.timeOrNull('createdAt') ?? j.day('date'),
      transferFee: j.moneyOrNull('transferFee'),
      transferFeePayer: switch (j['transferFeePayer']) {
        'source' => FeePayer.source,
        'destination' => FeePayer.destination,
        _ => null,
      },
      expenseFee: j.moneyOrNull('expenseFee'),
      instrumentName: j.str('instrumentName'),
    );

/// Active wallets only are offered as filters (as the web's master list).
WalletOption walletOptionFromJson(Json j) => WalletOption(id: j['id'] as int, name: j['name'] as String, currency: j['currency'] as String? ?? 'EGP');

RefOption refOptionFromJson(Json j) => RefOption(
      id: j['id'] as int,
      name: j['name'] as String,
      color: j.colorOrNull('color'),
      subcategories: [for (final s in j.list('subcategories')) RefOption(id: s['id'] as int, name: s['name'] as String)],
    );
