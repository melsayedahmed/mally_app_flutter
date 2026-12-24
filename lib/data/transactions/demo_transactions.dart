import 'dart:math';

import '../../core/money/money.dart';
import 'transaction_models.dart';

/// DEMO DATA for the visual review of «العمليات». Every record here is
/// invented — names, amounts, notes — and the screen says so; nothing comes
/// from, or goes to, the Mally API. Amounts are exact (piasters), like the API's.
/// A month's records are generated the same way every time (seeded by the month).

const _cash = (1, 'كاش');
const _bank = (2, 'البنك');
const _insta = (3, 'إنستاباي');

const _tagEssential = TagRef(id: 1, name: 'ضروري', color: TagColor.red);
const _tagHome = TagRef(id: 2, name: 'البيت', color: TagColor.blue);
const _tagWork = TagRef(id: 3, name: 'شغل', color: TagColor.violet);
const _tagSubscriptions = TagRef(id: 4, name: 'اشتراكات', color: TagColor.teal);

const _categories = [
  RefOption(id: 1, name: 'بقالة', color: 0xFF16A34A),
  RefOption(id: 2, name: 'مطاعم', color: 0xFFF97316),
  RefOption(id: 3, name: 'مواصلات', color: 0xFF0EA5E9),
  RefOption(id: 4, name: 'فواتير', color: 0xFF8B5CF6),
  RefOption(id: 5, name: 'صحة', color: 0xFFF43F5E),
  RefOption(id: 6, name: 'تسوق', color: 0xFFEC4899),
  RefOption(id: 7, name: 'ترفيه', color: 0xFFF59E0B),
  RefOption(id: 8, name: 'رسوم', color: 0xFF64748B),
  RefOption(id: 9, name: 'جمعيات', color: 0xFF14B8A6),
];
const _sources = [RefOption(id: 1, name: 'مرتب'), RefOption(id: 2, name: 'فريلانس'), RefOption(id: 3, name: 'عوائد شهادات')];

const demoFilterOptions = FilterOptions(
  wallets: [
    WalletOption(id: 1, name: 'كاش', currency: 'EGP'),
    WalletOption(id: 2, name: 'البنك', currency: 'EGP'),
    WalletOption(id: 3, name: 'إنستاباي', currency: 'EGP'),
  ],
  categories: _categories,
  incomeSources: _sources,
  tags: [_tagEssential, _tagHome, _tagWork, _tagSubscriptions],
);

/// One month of the demo account: its income and expense records, and every wallet movement (the ledger).
class DemoMonth {
  DemoMonth(this.records, this.ledger);

  DemoMonth.empty()
      : records = [],
        ledger = [];

  final List<TxRecord> records;

  /// Newest first, like `GET /api/ledger`.
  final List<LedgerMovement> ledger;
}

/// Daily spending to draw from: category, description, range in pounds, wallet, tags.
const _daily = [
  (1, 'سوبر ماركت', 150, 1400, _cash, [_tagHome]),
  (2, 'غدا', 120, 450, _cash, <TagRef>[]),
  (2, 'قهوة', 45, 120, _insta, <TagRef>[]),
  (3, 'أوبر', 60, 240, _insta, <TagRef>[]),
  (3, 'بنزين', 400, 900, _bank, <TagRef>[]),
  (6, 'ملابس', 350, 1800, _bank, <TagRef>[]),
  (7, 'سينما', 180, 400, _insta, <TagRef>[]),
  (5, 'صيدلية', 80, 600, _cash, [_tagEssential]),
];
const _notes = [null, null, null, 'مع العيلة', 'دفع نقدي', 'نص المبلغ على أحمد'];

DemoMonth demoMonth(int year, int month, DateTime now) {
  final rnd = Random(year * 100 + month);
  final current = year == now.year && month == now.month;
  final lastDay = current ? now.day : DateTime(year, month + 1, 0).day;
  int dayOf(int wanted) => min(wanted, lastDay);
  final base = (year * 100 + month) * 1000;
  var serial = 0;
  final records = <TxRecord>[];
  final others = <LedgerMovement>[];
  DateTime stamp(int day) => DateTime(year, month, day, 8 + rnd.nextInt(14), rnd.nextInt(60));
  Money pounds(int whole, [int piasters = 0]) => Money.fromPiasters(whole * 100 + piasters);

  TxRecord add({
    required TxKind kind,
    required int day,
    required (int, String) wallet,
    required RefOption ref,
    required Money amount,
    String? description,
    String? notes,
    List<TagRef> tags = const [],
    TxLink? link,
    Money? fee,
    Money? parent,
    Money? transferAmount,
    Money? outgoing,
  }) {
    final created = stamp(day);
    final record = TxRecord(
      kind: kind,
      id: base + ++serial,
      date: DateTime(year, month, day),
      amount: amount,
      walletId: wallet.$1,
      walletName: wallet.$2,
      currency: 'EGP',
      refId: ref.id,
      refName: ref.name,
      refColor: ref.color,
      description: description,
      notes: notes,
      tags: tags,
      linkedTo: link,
      createdAt: created,
      // Some records were edited later.
      updatedAt: rnd.nextInt(5) == 0 ? created.add(Duration(hours: 1 + rnd.nextInt(30))) : created,
      feeAmount: fee,
      parentAmount: parent,
      transferAmount: transferAmount,
      outgoingTotal: outgoing,
    );
    records.add(record);
    return record;
  }

  void move(MovementKind kind, int day, (int, String) wallet, Money amount, String description, {Money? transferFee, FeePayer? payer}) {
    others.add(LedgerMovement(
      kind: kind,
      sourceId: base + 900 + others.length,
      walletId: wallet.$1,
      walletName: wallet.$2,
      currency: 'EGP',
      date: DateTime(year, month, day),
      amount: amount,
      description: description,
      createdAt: stamp(day),
      transferFee: transferFee,
      transferFeePayer: payer,
    ));
  }

  // Income.
  add(kind: TxKind.income, day: 1, wallet: _bank, ref: _sources[0], amount: pounds(20000), description: 'مرتب الشهر', tags: [_tagWork]);
  add(kind: TxKind.income, day: dayOf(12), wallet: _insta, ref: _sources[1], amount: pounds(3500), description: 'مشروع تصميم', link: TxLink.freelance);
  add(kind: TxKind.income, day: dayOf(20), wallet: _bank, ref: _sources[1], amount: pounds(1250, 50), notes: 'دفعة أولى', tags: [_tagWork]);
  add(kind: TxKind.income, day: dayOf(15), wallet: _bank, ref: _sources[2], amount: pounds(1625), description: 'عائد شهادة 7781', link: TxLink.certificate);

  // Bills, an association installment, and a transfer with its fee.
  final bill = add(kind: TxKind.expense, day: dayOf(3), wallet: _insta, ref: _categories[3], amount: pounds(640, 25), description: 'فاتورة كهرباء', tags: [_tagEssential, _tagHome], fee: pounds(5));
  add(kind: TxKind.expense, day: bill.date.day, wallet: _insta, ref: _categories[7], amount: pounds(5), description: 'رسوم إنستاباي', link: TxLink.expenseFee, parent: bill.amount);
  add(kind: TxKind.expense, day: dayOf(5), wallet: _bank, ref: _categories[3], amount: pounds(450), description: 'إنترنت البيت', tags: [_tagSubscriptions, _tagHome]);
  add(kind: TxKind.expense, day: dayOf(5), wallet: _cash, ref: _categories[8], amount: pounds(2000), description: 'جمعية العيلة — القسط 4', link: TxLink.association);
  final transferDay = dayOf(8);
  add(kind: TxKind.expense, day: transferDay, wallet: _bank, ref: _categories[7], amount: pounds(5), description: 'رسوم تحويل', link: TxLink.transfer, transferAmount: pounds(3000), outgoing: pounds(3005));
  move(MovementKind.transferOut, transferDay, _bank, pounds(3000), 'سحب للمصاريف', transferFee: pounds(5), payer: FeePayer.source);
  move(MovementKind.transferIn, transferDay, _cash, pounds(3000), 'سحب للمصاريف');
  move(MovementKind.loanGiven, dayOf(10), _cash, pounds(500), 'سلفة لأحمد');
  move(MovementKind.debtRepayment, dayOf(18), _bank, pounds(1000), 'قسط دين العربية');
  move(MovementKind.goldPurchase, dayOf(22), _bank, pounds(4000), 'جرام ذهب عيار 21');

  // Everyday spending: none to three a day — today at least one, so the current month always has a «today».
  const piasterSteps = [0, 0, 0, 50, 25, 75];
  for (var day = 1; day <= lastDay; day++) {
    final count = current && day == lastDay ? 1 + rnd.nextInt(3) : rnd.nextInt(4);
    for (var i = 0; i < count; i++) {
      final (cat, description, low, high, wallet, tags) = _daily[rnd.nextInt(_daily.length)];
      add(
        kind: TxKind.expense,
        day: day,
        wallet: wallet,
        ref: _categories[cat - 1],
        amount: pounds(low + rnd.nextInt(high - low), piasterSteps[rnd.nextInt(piasterSteps.length)]),
        description: description,
        notes: _notes[rnd.nextInt(_notes.length)],
        tags: tags,
      );
    }
  }

  final ledger = [
    for (final r in records)
      LedgerMovement(
        kind: r.kind == TxKind.income ? MovementKind.income : MovementKind.expense,
        sourceId: r.id,
        walletId: r.walletId,
        walletName: r.walletName,
        currency: r.currency,
        date: r.date,
        amount: r.amount,
        description: r.description ?? r.notes,
        createdAt: r.createdAt,
        expenseFee: r.hasFee ? r.feeAmount : null,
      ),
    ...others,
  ]..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
  return DemoMonth(records, ledger);
}
