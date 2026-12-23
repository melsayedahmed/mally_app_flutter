import 'package:material_ui/material_ui.dart';

import '../../core/money/money.dart';

/// The shapes of the API's transaction endpoints (packages/shared types),
/// money kept exact. Field names follow the API so the real mapping is a
/// straight `fromJson` later. Nothing here calculates money.

enum TxKind {
  income('income'),
  expense('expenses');

  const TxKind(this.path);

  /// The API collection: `/api/income`, `/api/expenses`.
  final String path;
}

/// How a movement counts in reports (WALLET_MOVEMENT_CLASS); [other] is a kind this build doesn't know yet.
enum MovementClass { income, expense, transfer, receivable, liability, investment, savings, adjustment, other }

/// Every kind of wallet movement (WALLET_MOVEMENT_KINDS), with its effect on
/// the wallet (+1 / −1, WALLET_MOVEMENT_EFFECT), class and Arabic label.
enum MovementKind {
  income('income', 1, MovementClass.income, 'دخل'),
  expense('expense', -1, MovementClass.expense, 'مصروف'),
  transferIn('transfer_in', 1, MovementClass.transfer, 'تحويل وارد'),
  transferOut('transfer_out', -1, MovementClass.transfer, 'تحويل صادر'),
  loanGiven('loan_given', -1, MovementClass.receivable, 'سلفة ممنوحة'),
  loanRepaymentReceived('loan_repayment_received', 1, MovementClass.receivable, 'سداد سلفة'),
  debtReceived('debt_received', 1, MovementClass.liability, 'دين مستلم'),
  debtRepayment('debt_repayment', -1, MovementClass.liability, 'سداد دين'),
  goldPurchase('gold_purchase', -1, MovementClass.investment, 'شراء ذهب'),
  goldSale('gold_sale', 1, MovementClass.investment, 'بيع ذهب'),
  certificatePurchase('certificate_purchase', -1, MovementClass.investment, 'شراء شهادة'),
  certificateRedemption('certificate_redemption', 1, MovementClass.investment, 'استرداد شهادة'),
  associationPayout('association_payout', 1, MovementClass.savings, 'استلام جمعية'),
  investmentFunding('investment_funding', -1, MovementClass.investment, 'تمويل محفظة استثمار'),
  investmentReturn('investment_return', 1, MovementClass.investment, 'عائد من محفظة استثمار'),
  cloudFunding('cloud_funding', -1, MovementClass.investment, 'إيداع في سحابة ادخار'),
  cloudReturn('cloud_return', 1, MovementClass.investment, 'سحب من سحابة ادخار'),
  cardExternalPayment('card_external_payment', 1, MovementClass.liability, 'سداد قسط بدون محفظة'),
  assetPayment('asset_payment', -1, MovementClass.investment, 'قسط أصل'),
  /// Closing a wallet merged into an account (P1·S8): the same money recorded twice leaves the net worth. Never
  /// income or expense; `_in` is reserved.
  consolidationAdjustmentOut('consolidation_adjustment_out', -1, MovementClass.adjustment, 'تسوية دمج حسابات'),
  consolidationAdjustmentIn('consolidation_adjustment_in', 1, MovementClass.adjustment, 'تسوية دمج حسابات'),
  /// Money given back for an expense (P1·S10): spending given back in the month it came, never income.
  expenseRefund('expense_refund', 1, MovementClass.expense, 'استرداد مصروف'),

  /// A kind added to the server after this build (P1·S12): shown as «حركة أخرى», never as income or expense, its
  /// direction unknown here (0). Balances and running balances always come from the server, so nothing is counted
  /// from it; the movement's own kind is kept in [LedgerMovement.rawKind].
  unknown('', 0, MovementClass.other, 'حركة أخرى');

  const MovementKind(this.api, this.effect, this.movementClass, this.label);

  final String api;
  final int effect;
  final MovementClass movementClass;

  /// Arabic key for `context.t`.
  final String label;

  bool get isInflow => effect == 1;

  /// Never fails: a kind this build doesn't know is [unknown] (an older build failed the whole list on one).
  static MovementKind fromApi(String? value) => value == null || value.isEmpty ? unknown : values.firstWhere((k) => k.api == value, orElse: () => unknown);
}

/// The tag colours (TAG_COLORS).
enum TagColor { slate, red, orange, amber, green, teal, blue, violet, pink }

@immutable
class TagRef {
  const TagRef({required this.id, required this.name, required this.color});

  final int id;
  final String name;
  final TagColor color;
}

/// Why a record is managed by another module (the API's `linkedTo`).
enum TxLink { association, certificate, freelance, transfer, expenseFee, installmentPlan, debt, asset }

/// One income or expense record as listed (IncomeListItem / ExpenseListItem).
@immutable
class TxRecord {
  const TxRecord({
    required this.kind,
    required this.id,
    required this.date,
    required this.amount,
    required this.walletId,
    required this.walletName,
    required this.currency,
    required this.refId,
    required this.refName,
    required this.refColor,
    required this.description,
    required this.notes,
    required this.tags,
    required this.linkedTo,
    required this.createdAt,
    required this.updatedAt,
    this.feeAmount,
    this.parentAmount,
    this.transferAmount,
    this.outgoingTotal,
    this.instrumentId,
    this.instrumentName,
    this.instrumentKind,
    this.subcategoryId,
    this.subcategoryName,
    this.originalAmount,
    this.originalCurrency,
    this.originalRate,
  });

  final TxKind kind;
  final int id;

  /// Expense: its subcategory (of the category), or null — the category alone.
  final int? subcategoryId;
  final String? subcategoryName;

  /// What a list shows: «أكل · غدا», or the category / source alone.
  String get refLabel => subcategoryName == null ? refName : '$refName · $subcategoryName';

  /// The record's day (the API's ISO date).
  final DateTime date;
  final Money amount;
  final int walletId;
  final String walletName;

  /// The wallet's currency: every amount of the record is in it.
  final String currency;

  /// Income source (income) or category (expense).
  final int refId;
  final String refName;

  /// The category's colour (ARGB); income sources have none.
  final int? refColor;
  final String? description;
  final String? notes;
  final List<TagRef> tags;
  final TxLink? linkedTo;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Expense: the fee charged with it (its own expense row); null or zero when none.
  final Money? feeAmount;

  /// A fee row: the amount of the expense it belongs to.
  final Money? parentAmount;

  /// A transfer fee row: the transfer it belongs to (`amount` stays the fee).
  final Money? transferAmount;

  /// A transfer fee row paid by the source: transfer + fee, what left the wallet.
  final Money? outgoingTotal;

  /// The payment instrument it was made with (P1·S7): null on every record made without one. Never part of a figure.
  final int? instrumentId;
  final String? instrumentName;

  /// The instrument's kind as the API names it (debit_card, instapay…).
  final String? instrumentKind;

  bool get hasFee => feeAmount != null && feeAmount!.isPositive;

  /// Expense paid in another currency (server 0142, «الشراء كان بعملة تانية»): what was paid, its currency and the
  /// bank's rate (1 BASE = rate QUOTE, [ratePair]'s pair). [amount] is its conversion into the wallet's currency.
  final Money? originalAmount;
  final String? originalCurrency;
  final String? originalRate;

  bool get paidInOtherCurrency => originalAmount != null && originalCurrency != null && originalRate != null;
}

/// An amount with its currency: totals are kept per currency, never added across currencies.
@immutable
class CurrencyAmount {
  const CurrencyAmount({required this.currency, required this.amount, required this.count});

  final String currency;
  final Money amount;
  final int count;
}

/// One page of `/api/income` or `/api/expenses` (TransactionPage).
@immutable
class TxPage {
  const TxPage({required this.items, required this.total, required this.totals, required this.page, required this.pageSize});

  final List<TxRecord> items;

  /// Rows matching the filters, over all pages.
  final int total;

  /// The matching rows' sum per currency (the account's first), over all pages.
  final List<CurrencyAmount> totals;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;
}

enum FeePayer { source, destination }

/// One wallet movement of the month (`GET /api/ledger`, LedgerEntry).
@immutable
class LedgerMovement {
  const LedgerMovement({
    required this.kind,
    required this.sourceId,
    required this.walletId,
    required this.walletName,
    required this.currency,
    required this.date,
    required this.amount,
    required this.description,
    required this.createdAt,
    this.transferFee,
    this.transferFeePayer,
    this.expenseFee,
    this.instrumentName,
    this.serverKind,
  });

  final MovementKind kind;

  /// The kind exactly as the server sent it (null for movements made on the phone).
  final String? serverKind;

  /// The movement's own kind, kept even when this build doesn't know it ([MovementKind.unknown]).
  String get rawKind => serverKind ?? kind.api;

  /// The id of the record behind it (an income, an expense, a transfer…).
  final int sourceId;
  final int walletId;
  final String walletName;
  final String currency;
  final DateTime date;

  /// Unsigned; [MovementKind.effect] gives the direction.
  final Money amount;
  final String? description;
  final DateTime createdAt;
  final Money? transferFee;
  final FeePayer? transferFeePayer;
  final Money? expenseFee;

  /// A statement line: the payment instrument of this wallet's side (null without one).
  final String? instrumentName;
}

/// The month's totals (`GET /api/reports/monthly` → summary).
@immutable
class MonthTotals {
  const MonthTotals({required this.totalIncome, required this.totalExpenses, required this.net});

  final Money totalIncome;
  final Money totalExpenses;
  final Money net;
}

@immutable
class WalletOption {
  const WalletOption({required this.id, required this.name, required this.currency});

  final int id;
  final String name;
  final String currency;
}

/// A payment instrument as a filter choice (P1·S7): its wallet, name, last four digits and status.
@immutable
class InstrumentOption {
  const InstrumentOption({required this.id, required this.walletId, required this.name, this.lastFour, this.status = 'active'});

  final int id;
  final int walletId;
  final String name;
  final String? lastFour;

  /// active · inactive · archived
  final String status;
}

/// A category (with its colour) or an income source.
@immutable
class RefOption {
  const RefOption({required this.id, required this.name, this.color, this.subcategories = const []});

  final int id;
  final String name;
  final int? color;

  /// A category's subcategories (empty for everything else).
  final List<RefOption> subcategories;
}

/// What the filter sheet offers (master data).
@immutable
class FilterOptions {
  const FilterOptions({required this.wallets, required this.categories, required this.incomeSources, required this.tags, this.instruments = const []});

  final List<WalletOption> wallets;
  final List<RefOption> categories;
  final List<RefOption> incomeSources;
  final List<TagRef> tags;

  /// Every payment instrument (archived too: their records stay), for the filter (P1·S7).
  final List<InstrumentOption> instruments;

  List<String> get currencies => {for (final w in wallets) w.currency}.toList();
}

/// The query of an income or expense list (incomeListQuerySchema / expenseListQuerySchema).
@immutable
class TxQuery {
  const TxQuery({
    required this.kind,
    required this.year,
    required this.month,
    this.walletId,
    this.currency,
    this.refId,
    this.subcategoryId,
    this.instrumentId,
    this.search,
    this.tagIds = const [],
    this.page = 1,
    this.pageSize = 30,
  });

  /// Expenses: only this subcategory.
  final int? subcategoryId;

  final TxKind kind;
  final int year;
  final int month;
  final int? walletId;
  final String? currency;

  /// `incomeSourceId` or `categoryId`.
  final int? refId;

  /// Records made with this payment instrument.
  final int? instrumentId;
  final String? search;

  /// Records carrying any of these tags.
  final List<int> tagIds;
  final int page;
  final int pageSize;

  TxQuery atPage(int page) => TxQuery(kind: kind, year: year, month: month, walletId: walletId, currency: currency, refId: refId, subcategoryId: subcategoryId, instrumentId: instrumentId, search: search, tagIds: tagIds, page: page, pageSize: pageSize);

  /// The query string the API takes (sorted by date, newest first, like the phone web page).
  Map<String, String> toParameters() => {
        'year': '$year',
        'month': '$month',
        'walletId': ?walletId?.toString(),
        'currency': ?currency,
        if (refId != null) (kind == TxKind.income ? 'incomeSourceId' : 'categoryId'): '$refId',
        if (kind == TxKind.expense && subcategoryId != null) 'subcategoryId': '$subcategoryId',
        'instrumentId': ?instrumentId?.toString(),
        'search': ?search,
        if (tagIds.isNotEmpty) 'tagIds': tagIds.join(','),
        'sortBy': 'date',
        'sortDir': 'desc',
        'page': '$page',
        'pageSize': '$pageSize',
      };
}
