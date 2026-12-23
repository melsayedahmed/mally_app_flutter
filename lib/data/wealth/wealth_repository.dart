import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart' show serverOnly;
import '../wallets/wallets_repository.dart';

// P4 — wealth: assets & properties (with their payment plans and Time Share
// years), savings certificates, gold & silver, and zakat. Every value, gain,
// schedule and zakat figure is the server's (packages/shared); the app shows
// them and sends what the user enters.

// ---------------------------------------------------------------- assets

const assetCategories = ['real_estate', 'vehicle', 'business', 'other', 'time_share'];
const assetCategoryLabels = {'real_estate': 'العقارات', 'vehicle': 'السيارات والمركبات', 'business': 'المشروعات التجارية', 'other': 'أصول أخرى', 'time_share': 'تايم شير'};
const assetSubtypes = {
  'real_estate': ['apartment', 'villa', 'duplex', 'penthouse', 'chalet', 'shop', 'office', 'clinic', 'commercial_unit', 'land', 'other_real_estate'],
  'vehicle': ['car', 'other_vehicle'],
  'business': ['commercial_project', 'business_share'],
  'other': ['artwork', 'watch', 'equipment', 'other_valuable'],
  'time_share': ['time_share'],
};
const assetSubtypeLabels = {
  'apartment': 'شقة',
  'villa': 'فيلا',
  'duplex': 'دوبلكس',
  'penthouse': 'بنتهاوس',
  'chalet': 'شاليه',
  'shop': 'محل',
  'office': 'مكتب إداري',
  'clinic': 'عيادة',
  'commercial_unit': 'وحدة تجارية أو إدارية',
  'land': 'أرض',
  'other_real_estate': 'عقار آخر',
  'car': 'سيارة',
  'other_vehicle': 'مركبة أخرى',
  'commercial_project': 'مشروع تجاري',
  'business_share': 'حصة في مشروع أو شركة',
  'artwork': 'لوحة فنية',
  'watch': 'ساعة',
  'equipment': 'معدات وآلات',
  'other_valuable': 'ممتلكات ثمينة أخرى',
  'time_share': 'تايم شير',
};
const assetStatusLabels = {'owned': 'مملوك', 'sold': 'مُباع', 'archived': 'مؤرشف'};
const assetLineStatusLabels = {'paid': 'مدفوعة', 'partial': 'مدفوعة جزئياً', 'overdue': 'متأخرة', 'due': 'مستحقة اليوم', 'upcoming': 'قادمة', 'unscheduled': 'بانتظار موعد الاستلام'};

class AssetPlanSummary {
  const AssetPlanSummary({required this.total, required this.paid, required this.remaining, required this.principalRemaining, required this.progressPercent, required this.overdueCount, required this.overdueAmount, required this.next});
  factory AssetPlanSummary.fromJson(Json j) {
    final next = j['next'] as Json?;
    return AssetPlanSummary(
      total: j.money('total'),
      paid: j.money('paid'),
      remaining: j.money('remaining'),
      principalRemaining: j.money('principalRemaining'),
      progressPercent: j.str('progressPercent'),
      overdueCount: j['overdueCount'] as int? ?? 0,
      overdueAmount: j.money('overdueAmount'),
      next: next == null ? null : (date: next.day('date'), amount: next.money('amount'), label: next.str('label') ?? ''),
    );
  }
  final Money total;
  final Money paid;
  final Money remaining;
  final Money principalRemaining;
  final String? progressPercent;
  final int overdueCount;
  final Money overdueAmount;
  final ({DateTime date, Money amount, String label})? next;
}

class AssetItem {
  const AssetItem({required this.id, required this.category, required this.subtype, required this.name, required this.purchaseDate, required this.purchasePrice, required this.currentValue, required this.valuedOn, required this.ownershipPercent, required this.valueBasis, required this.status, required this.soldOn, required this.salePrice, required this.includeInNetWorth, required this.attributableValue, required this.totalMarketValue, required this.attributableCost, required this.unrealizedGain, required this.unrealizedGainPercent, required this.realizedGain, required this.duplicateOf, required this.plan, required this.details, required this.notes, this.incomeSourceId});
  factory AssetItem.fromJson(Json j) => AssetItem(
        id: j['id'] as int,
        category: j['category'] as String,
        subtype: j['subtype'] as String,
        name: j.str('name') ?? '',
        purchaseDate: j.dayOrNull('purchaseDate'),
        purchasePrice: j.moneyOrNull('purchasePrice'),
        currentValue: j.money('currentValue'),
        valuedOn: j.dayOrNull('valuedOn'),
        ownershipPercent: j.str('ownershipPercent') ?? '100',
        valueBasis: j.str('valueBasis') ?? 'whole',
        status: j['status'] as String,
        soldOn: j.dayOrNull('soldOn'),
        salePrice: j.moneyOrNull('salePrice'),
        includeInNetWorth: j['includeInNetWorth'] as bool? ?? true,
        attributableValue: j.money('attributableValue'),
        totalMarketValue: j.money('totalMarketValue'),
        attributableCost: j.moneyOrNull('attributableCost'),
        unrealizedGain: j.moneyOrNull('unrealizedGain'),
        unrealizedGainPercent: j.str('unrealizedGainPercent'),
        realizedGain: j.moneyOrNull('realizedGain'),
        duplicateOf: j['duplicateOf'] as int?,
        plan: j['plan'] == null ? null : AssetPlanSummary.fromJson(j.obj('plan')),
        details: (j['details'] as Json?) ?? const {},
        notes: j.str('notes'),
        incomeSourceId: j['incomeSourceId'] as int?,
      );
  final int id;
  final String category;
  final String subtype;
  final String name;
  final DateTime? purchaseDate;
  final Money? purchasePrice;
  final Money currentValue;
  final DateTime? valuedOn;
  final String ownershipPercent;
  final String valueBasis;
  final String status;
  final DateTime? soldOn;
  final Money? salePrice;
  final bool includeInNetWorth;
  final Money attributableValue;
  final Money totalMarketValue;
  final Money? attributableCost;
  final Money? unrealizedGain;
  final String? unrealizedGainPercent;
  final Money? realizedGain;
  final int? duplicateOf;
  final AssetPlanSummary? plan;
  final Json details;
  final String? notes;

  /// The income source its rent is recorded under (kept on every edit).
  final int? incomeSourceId;

  bool get counts => status == 'owned' && includeInNetWorth;
}

class AssetsOverview {
  const AssetsOverview({required this.assets, required this.count, required this.excludedCount, required this.attributableValue, required this.totalMarketValue, required this.byCategory, required this.installmentsRemaining, required this.history});
  factory AssetsOverview.fromJson(Json j) {
    final s = j.obj('summary');
    return AssetsOverview(
      assets: [for (final a in j.list('assets')) AssetItem.fromJson(a)],
      count: s['count'] as int,
      excludedCount: s['excludedCount'] as int,
      attributableValue: s.money('attributableValue'),
      totalMarketValue: s.money('totalMarketValue'),
      byCategory: [for (final c in s.list('byCategory')) (category: c['category'] as String, count: c['count'] as int, value: c.money('attributableValue'))],
      installmentsRemaining: s.money('installmentsRemaining'),
      history: [for (final h in s.list('history')) (year: h['year'] as int, value: h.moneyOrNull('value'), missing: h['missing'] as int)],
    );
  }
  final List<AssetItem> assets;
  final int count;
  final int excludedCount;
  final Money attributableValue;
  final Money totalMarketValue;
  final List<({String category, int count, Money value})> byCategory;
  final Money installmentsRemaining;
  final List<({int year, Money? value, int missing})> history;
}

class AssetValuation {
  const AssetValuation({required this.valuedOn, required this.previousValue, required this.newValue, required this.note});
  factory AssetValuation.fromJson(Json j) => AssetValuation(valuedOn: j.day('valuedOn'), previousValue: j.moneyOrNull('previousValue'), newValue: j.money('newValue'), note: j.str('note'));
  final DateTime valuedOn;
  final Money? previousValue;
  final Money newValue;
  final String? note;
}

class AssetDetail {
  const AssetDetail({required this.asset, required this.valuations, required this.rental});
  factory AssetDetail.fromJson(Json j) {
    final r = j['rental'] as Json?;
    return AssetDetail(
      asset: AssetItem.fromJson(j.obj('asset')),
      valuations: [for (final v in j.list('valuations')) AssetValuation.fromJson(v)],
      rental: r == null ? null : (source: r.str('incomeSourceName') ?? '', total: r.money('total'), last12Months: r.money('last12Months'), count: r['count'] as int),
    );
  }
  final AssetItem asset;
  final List<AssetValuation> valuations;
  final ({String source, Money total, Money last12Months, int count})? rental;
}

class AssetPlanLine {
  const AssetPlanLine({required this.id, required this.label, required this.component, required this.net, required this.paid, required this.remaining, required this.status, required this.date});
  factory AssetPlanLine.fromJson(Json j) => AssetPlanLine(id: j['id'] as int, label: j.str('label') ?? '', component: j['component'] as String, net: j.money('net'), paid: j.money('paid'), remaining: j.money('remaining'), status: j['status'] as String, date: j.dayOrNull('resolvedDate'));
  final int id;
  final String label;
  final String component;
  final Money net;
  final Money paid;
  final Money remaining;
  final String status;
  final DateTime? date;
}

class AssetPayment {
  const AssetPayment({required this.id, required this.date, required this.amount, required this.principalAmount, required this.costAmount, required this.method, required this.walletName, required this.reversedAt, required this.reversalReason, required this.notes});
  factory AssetPayment.fromJson(Json j) => AssetPayment(
        id: j['id'] as int,
        date: j.day('date'),
        amount: j.money('amount'),
        principalAmount: j.money('principalAmount'),
        costAmount: j.money('costAmount'),
        method: j['method'] as String,
        walletName: j.str('walletName'),
        reversedAt: j.timeOrNull('reversedAt'),
        reversalReason: j.str('reversalReason'),
        notes: j.str('notes'),
      );
  final int id;
  final DateTime date;
  final Money amount;
  final Money principalAmount;
  final Money costAmount;
  final String method;
  final String? walletName;
  final DateTime? reversedAt;
  final String? reversalReason;
  final String? notes;
}

class TimeShareYear {
  const TimeShareYear({required this.year, required this.willUse, required this.amount, required this.dueDate, required this.paid, required this.remaining, required this.status, this.usedAmount, this.unusedAmount, this.overrideAmount, this.notes});
  factory TimeShareYear.fromJson(Json j) => TimeShareYear(
        year: j['year'] as int,
        willUse: j['willUse'] as bool?,
        amount: j.money('amount'),
        dueDate: j.day('dueDate'),
        paid: j.money('paid'),
        remaining: j.money('remaining'),
        status: j.str('status'),
        usedAmount: j.moneyOrNull('usedAmount'),
        unusedAmount: j.moneyOrNull('unusedAmount'),
        overrideAmount: j.moneyOrNull('overrideAmount'),
        notes: j.str('notes'),
      );
  final int year;
  final bool? willUse;
  final Money amount;
  final DateTime dueDate;
  final Money paid;
  final Money remaining;
  final String? status;

  /// The maintenance when the unit is used / not used that year (the asset's details).
  final Money? usedAmount;
  final Money? unusedAmount;

  /// An amount typed for this year instead (a notice from the resort).
  final Money? overrideAmount;
  final String? notes;
}

/// A file kept with an asset (a contract, a receipt): PDF or an image.
class AssetDocument {
  const AssetDocument({required this.id, required this.name, required this.contentType, required this.size, required this.createdAt});
  factory AssetDocument.fromJson(Json j) => AssetDocument(id: j['id'] as int, name: j.str('name') ?? '', contentType: j.str('contentType') ?? 'application/octet-stream', size: (j['size'] as num?)?.toInt() ?? 0, createdAt: j.timeOrNull('createdAt'));
  final int id;
  final String name;
  final String contentType;
  final int size;
  final DateTime? createdAt;
}

/// A dated note in an asset's timeline (a delivery update, a visit).
class AssetNote {
  const AssetNote({required this.id, required this.date, required this.text});
  factory AssetNote.fromJson(Json j) => AssetNote(id: j['id'] as int, date: j.day('date'), text: j.str('text') ?? '');
  final int id;
  final DateTime date;
  final String text;
}

class AssetPlanView {
  const AssetPlanView({required this.lines, required this.total, required this.paid, required this.remaining, required this.progressPercent, required this.overdueCount, required this.overdueAmount, required this.payments, required this.timeShareYears, this.documents = const [], this.notes = const []});
  factory AssetPlanView.fromJson(Json j) {
    final t = j.obj('plan').obj('totals');
    return AssetPlanView(
      lines: [for (final l in j.obj('plan').list('lines')) AssetPlanLine.fromJson(l)],
      total: t.money('total'),
      paid: t.money('paid'),
      remaining: t.money('remaining'),
      progressPercent: t.str('progressPercent'),
      overdueCount: t.obj('overdue')['count'] as int,
      overdueAmount: t.obj('overdue').money('amount'),
      payments: [for (final p in j.list('payments')) AssetPayment.fromJson(p)],
      timeShareYears: [for (final y in j.list('timeShareYears')) TimeShareYear.fromJson(y)],
      documents: [for (final d in j.list('documents')) AssetDocument.fromJson(d)],
      notes: [for (final u in j.list('updates')) AssetNote.fromJson(u)],
    );
  }
  final List<AssetPlanLine> lines;
  final Money total;
  final Money paid;
  final Money remaining;
  final String? progressPercent;
  final int overdueCount;
  final Money overdueAmount;
  final List<AssetPayment> payments;
  final List<TimeShareYear> timeShareYears;
  final List<AssetDocument> documents;
  final List<AssetNote> notes;
}

// ---------------------------------------------------------------- certificates

const certificateFrequencies = ['monthly', 'quarterly', 'semi_annual', 'annual', 'at_maturity'];
const certificateFrequencyLabels = {'monthly': 'شهري', 'quarterly': 'ربع سنوي', 'semi_annual': 'نصف سنوي', 'annual': 'سنوي', 'at_maturity': 'في نهاية المدة'};
const certificateStatusLabels = {'active': 'سارية', 'near_maturity': 'قرب الاستحقاق', 'matured': 'مستحقة', 'redeemed': 'مستردة'};
const certificateReturnStatusLabels = {'expected': 'متوقع', 'received': 'مستلم'};

class CertificateReturn {
  const CertificateReturn({required this.id, required this.sequence, required this.dueDate, required this.amount, required this.status, required this.receivedDate, required this.actualAmount, required this.receiptMethod, required this.walletName, this.destinationWalletId});
  factory CertificateReturn.fromJson(Json j) => CertificateReturn(
        id: j['id'] as int,
        sequence: j['sequence'] as int,
        dueDate: j.day('dueDate'),
        amount: j.money('amount'),
        status: j['status'] as String,
        receivedDate: j.dayOrNull('receivedDate'),
        actualAmount: j.moneyOrNull('actualAmount'),
        receiptMethod: j.str('receiptMethod'),
        walletName: j.str('walletName') ?? j.str('destinationWalletName'),
        destinationWalletId: j['destinationWalletId'] as int?,
      );
  final int id;
  final int sequence;
  final DateTime dueDate;
  final Money amount;
  final String status;
  final DateTime? receivedDate;
  final Money? actualAmount;
  final String? receiptMethod;
  final String? walletName;

  /// Where this return is planned to go (null: chosen when it is received).
  final int? destinationWalletId;
}

class Certificate {
  const Certificate({required this.id, required this.number, required this.bankName, required this.principal, required this.currentRatePercent, required this.rateType, required this.startDate, required this.maturityDate, required this.durationYears, required this.payoutFrequency, required this.periodicReturn, required this.annualReturn, required this.totalReturn, required this.status, required this.daysRemaining, required this.receivedCount, required this.receivedTotal, required this.outstandingCount, required this.outstandingTotal, required this.nextReturn, required this.redeemedDate, required this.walletName, required this.returnWalletName, required this.returns, this.walletId, this.returnWalletId});
  factory Certificate.fromJson(Json j) {
    final next = j['nextReturn'] as Json?;
    return Certificate(
      id: j['id'] as int,
      number: j.str('certificateNumber') ?? '',
      bankName: j.str('bankName'),
      principal: j.money('principal'),
      currentRatePercent: j.str('currentRatePercent') ?? j.str('annualRatePercent') ?? '',
      rateType: j.str('rateType') ?? 'fixed',
      startDate: j.day('startDate'),
      maturityDate: j.day('maturityDate'),
      durationYears: j['durationYears'] as int? ?? 0,
      payoutFrequency: j.str('payoutFrequency') ?? 'quarterly',
      periodicReturn: j.money('periodicReturn'),
      annualReturn: j.money('annualReturn'),
      totalReturn: j.money('totalReturn'),
      status: j.str('status') ?? 'active',
      daysRemaining: j['daysRemaining'] as int? ?? 0,
      receivedCount: j['receivedCount'] as int? ?? 0,
      receivedTotal: j.money('receivedTotal'),
      outstandingCount: j['outstandingCount'] as int? ?? 0,
      outstandingTotal: j.money('outstandingTotal'),
      nextReturn: next == null ? null : (date: next.day('dueDate'), amount: next.money('expectedAmount')),
      redeemedDate: j.dayOrNull('redeemedDate'),
      walletName: j.str('walletName'),
      returnWalletName: j.str('returnWalletName'),
      returns: [for (final r in j.list('returns')) CertificateReturn.fromJson(r)],
      walletId: j['walletId'] as int?,
      returnWalletId: j['returnWalletId'] as int?,
    );
  }
  final int id;
  final String number;
  final String? bankName;
  final Money principal;
  final String currentRatePercent;
  final String rateType;
  final DateTime startDate;
  final DateTime maturityDate;
  final int durationYears;
  final String payoutFrequency;
  final Money periodicReturn;
  final Money annualReturn;
  final Money totalReturn;
  final String status;
  final int daysRemaining;
  final int receivedCount;
  final Money receivedTotal;
  final int outstandingCount;
  final Money outstandingTotal;
  final ({DateTime date, Money amount})? nextReturn;
  final DateTime? redeemedDate;
  final String? walletName;
  final String? returnWalletName;
  final List<CertificateReturn> returns;
  final int? walletId;
  final int? returnWalletId;
}

class CertificatesOverview {
  const CertificatesOverview({required this.certificates, required this.totalPrincipal, required this.heldPrincipal, required this.remainingReturns, required this.totalAnnualReturn, required this.totalReceivedReturns, required this.activeCount, required this.nearMaturityCount, required this.upcoming, required this.upcomingTotal});
  factory CertificatesOverview.fromJson(Json j) {
    final s = j.obj('summary');
    return CertificatesOverview(
      certificates: [for (final c in j.list('certificates')) Certificate.fromJson(c)],
      totalPrincipal: s.money('totalPrincipal'),
      heldPrincipal: s.money('heldPrincipal'),
      remainingReturns: s.money('remainingReturns'),
      totalAnnualReturn: s.money('totalAnnualReturn'),
      totalReceivedReturns: s.money('totalReceivedReturns'),
      activeCount: s['activeCount'] as int? ?? 0,
      nearMaturityCount: s['nearMaturityCount'] as int? ?? 0,
      upcoming: [for (final u in j.list('upcomingReturns')) (certificateId: u['certificateId'] as int, number: u.str('certificateNumber') ?? '', returnId: u['returnId'] as int, sequence: u['sequence'] as int? ?? 0, date: u.day('dueDate'), amount: u.money('expectedAmount'), destinationWalletId: u['destinationWalletId'] as int?, overdue: u['overdue'] as bool? ?? false)],
      upcomingTotal: j.money('upcomingTotal'),
    );
  }
  final List<Certificate> certificates;
  final Money totalPrincipal;
  final Money heldPrincipal;
  final Money remainingReturns;
  final Money totalAnnualReturn;
  final Money totalReceivedReturns;
  final int activeCount;
  final int nearMaturityCount;
  final List<({int certificateId, String number, int returnId, int sequence, DateTime date, Money amount, int? destinationWalletId, bool overdue})> upcoming;
  final Money upcomingTotal;
}

// ---------------------------------------------------------------- gold & silver

const goldKarats = [24, 22, 21, 18];
const silverFineness = [999, 925, 900, 800];

class GoldPiece {
  const GoldPiece({required this.id, required this.date, required this.karat, required this.weightGrams, required this.purchasePrice, required this.pricePerGram, required this.saleValue, required this.profit, required this.profitPercent, required this.remainingGrams, required this.soldGrams, required this.remainingCost, required this.description, required this.walletName, required this.valueSource, this.walletId, this.goldPricePerGram, this.notes});
  factory GoldPiece.fromJson(Json j) => GoldPiece(
        id: j['id'] as int,
        date: j.day('date'),
        karat: j['karat'] as int,
        weightGrams: j.str('weightGrams') ?? '0',
        purchasePrice: j.money('purchasePrice'),
        pricePerGram: j.moneyOrNull('pricePerGram'),
        saleValue: j.moneyOrNull('saleValue'),
        profit: j.moneyOrNull('profit'),
        profitPercent: j.str('profitPercent'),
        remainingGrams: j.str('remainingGrams') ?? '0',
        soldGrams: j.str('soldGrams') ?? '0',
        remainingCost: j.money('remainingCost'),
        description: j.str('description'),
        walletName: j.str('walletName'),
        valueSource: j.str('valueSource'),
        walletId: j['walletId'] as int?,
        goldPricePerGram: j.moneyOrNull('goldPricePerGram'),
        notes: j.str('notes'),
      );
  final int id;
  final DateTime date;
  final int karat;
  final String weightGrams;
  final Money purchasePrice;
  final Money? pricePerGram;
  final Money? saleValue;
  final Money? profit;
  final String? profitPercent;
  final String remainingGrams;
  final String soldGrams;
  final Money remainingCost;
  final String? description;
  final String? walletName;
  final String? valueSource;
  final int? walletId;
  /// The market price per gram written at purchase (null when not), as entered — not the derived cost per gram.
  final Money? goldPricePerGram;
  final String? notes;

  bool get soldOut => Money.parse(remainingGrams).isZero;
}

class GoldSale {
  const GoldSale({required this.id, required this.date, required this.karat, required this.weightGrams, required this.grossProceeds, required this.saleFees, required this.netProceeds, required this.costOfSold, required this.realizedProfit, required this.realizedPercent, required this.walletName, this.walletId, this.description, this.notes});
  factory GoldSale.fromJson(Json j) => GoldSale(
        id: j['id'] as int,
        date: j.day('date'),
        karat: j['karat'] as int,
        weightGrams: j.str('weightGrams') ?? '0',
        grossProceeds: j.money('grossProceeds'),
        saleFees: j.money('saleFees'),
        netProceeds: j.money('netProceeds'),
        costOfSold: j.moneyOrNull('costOfSold'),
        realizedProfit: j.moneyOrNull('realizedProfit'),
        realizedPercent: j.str('realizedPercent'),
        walletName: j.str('walletName'),
        walletId: j['walletId'] as int?,
        description: j.str('description'),
        notes: j.str('notes'),
      );
  final int id;
  final DateTime date;
  final int karat;
  final String weightGrams;
  final Money grossProceeds;
  final Money saleFees;
  final Money netProceeds;
  final Money? costOfSold;
  final Money? realizedProfit;
  final String? realizedPercent;
  final String? walletName;
  final int? walletId;
  final String? description;
  final String? notes;
}

class GoldOverview {
  const GoldOverview({required this.metal, required this.pieces, required this.sales, required this.totalGrams, required this.totalInvested, required this.averagePricePerGram, required this.estimatedValue, required this.pricedValue, required this.unpricedCost, required this.totalProfit, required this.profitPercent, required this.valuedCount, required this.unvaluedCount, required this.realizedProfit, required this.realizedPercent, required this.soldGrams, required this.netProceeds, required this.latestPrices});
  factory GoldOverview.fromJson(Json j) {
    final s = j.obj('summary');
    final r = j.obj('realized');
    return GoldOverview(
      metal: j.str('metal') ?? 'gold',
      pieces: [for (final t in j.list('transactions')) GoldPiece.fromJson(t)],
      sales: [for (final t in j.list('sales')) GoldSale.fromJson(t)],
      totalGrams: s.str('totalGrams') ?? '0',
      totalInvested: s.money('totalInvested'),
      averagePricePerGram: s.moneyOrNull('averagePricePerGram'),
      estimatedValue: s.money('estimatedCurrentValue'),
      pricedValue: s.money('pricedValue'),
      unpricedCost: s.money('unpricedCost'),
      totalProfit: s.money('totalProfit'),
      profitPercent: s.str('profitPercent'),
      valuedCount: s['valuedCount'] as int? ?? 0,
      unvaluedCount: s['unvaluedCount'] as int? ?? 0,
      realizedProfit: r.money('realizedProfit'),
      realizedPercent: r.str('realizedPercent'),
      soldGrams: r.str('soldGrams') ?? '0',
      netProceeds: r.money('netProceeds'),
      latestPrices: [
        for (final p in j.list('latestPrices'))
          (karat: p['karat'] as int, buy: p.money('buyPricePerGram'), sell: p.money('sellPricePerGram'), date: p.day('date'), source: p['autoSource'] as String?, updatedAt: p.timeOrNull('updatedAt')),
      ],
    );
  }
  final String metal;
  final List<GoldPiece> pieces;
  final List<GoldSale> sales;
  final String totalGrams;
  final Money totalInvested;
  final Money? averagePricePerGram;
  final Money estimatedValue;
  final Money pricedValue;
  final Money unpricedCost;
  final Money totalProfit;
  final String? profitPercent;
  final int valuedCount;
  final int unvaluedCount;
  final Money realizedProfit;
  final String? realizedPercent;
  final String soldGrams;
  final Money netProceeds;
  /// Today's price per purity: fetched automatically every 6 hours since server 0144 (`source` = the site), or one
  /// typed before that (`source` null). `updatedAt` is when it reached the account.
  final List<({int karat, Money buy, Money sell, DateTime date, String? source, DateTime? updatedAt})> latestPrices;
}

/// The gold calculators' karats (each has its own rows and price; the server's GOLD_KARATS, newest first).
const goldCalculatorKarats = [24, 22, 21, 18];

typedef GoldCalculatorRow = ({int id, int karat, String weight, String commission, String cashback, Money? buy, Money? sell});

/// The gold calculator of one karat (web GoldCalculatorView): that karat's day price, its rows, and how many rows each
/// karat has. A server from before karats sends only the 24K calculator (no karat): read as 24.
class GoldCalculator {
  const GoldCalculator({required this.buyPricePerGram, required this.sellPricePerGram, required this.priceDate, required this.rows, this.karat = 24, this.rowCounts = const {}});
  factory GoldCalculator.fromJson(Json j) {
    final p = j['prices'] as Json?;
    final karat = j['karat'] as int? ?? 24;
    final counts = j['rowCounts'] as Json?;
    return GoldCalculator(
      karat: karat,
      buyPricePerGram: p?.moneyOrNull('buyPricePerGram'),
      sellPricePerGram: p?.moneyOrNull('sellPricePerGram'),
      priceDate: p?.dayOrNull('date'),
      rows: [
        for (final r in j.list('rows'))
          (id: r['id'] as int? ?? 0, karat: r['karat'] as int? ?? karat, weight: r.str('weightGrams') ?? '', commission: r.str('commissionPerGram') ?? '0', cashback: r.str('cashbackPerGram') ?? '0', buy: r.moneyOrNull('buyPrice'), sell: r.moneyOrNull('sellPrice')),
      ],
      rowCounts: counts == null ? const {} : {for (final e in counts.entries) int.parse(e.key): e.value as int},
    );
  }
  final int karat;
  final Money? buyPricePerGram;
  final Money? sellPricePerGram;
  final DateTime? priceDate;
  final List<GoldCalculatorRow> rows;
  final Map<int, int> rowCounts;
}

// ---------------------------------------------------------------- zakat

class ZakatPart {
  const ZakatPart({required this.included, required this.base, required this.amount, required this.nisab, required this.hawl, required this.due, required this.lines});
  factory ZakatPart.fromJson(Json j) => ZakatPart(included: j['included'] as bool? ?? false, base: j.money('base'), amount: j.money('amount'), nisab: j.str('nisab') ?? '', hawl: j.str('hawl') ?? '', due: j.str('due') ?? '', lines: j.list('lines'));
  final bool included;
  final Money base;
  final Money amount;
  final String nisab;
  final String hawl;
  final String due;
  final List<Json> lines;
}

/// One thing else the account holds (or owes, `deduction`), valued today, and whether it is chosen.
typedef ZakatOtherItem = ({String key, String part, String label, Money amount, bool deduction, bool included});

/// Everything else chosen into the calculation (server engine v2); `available` false for another date than today.
class ZakatOthers {
  const ZakatOthers({required this.part, required this.available, required this.items, required this.assets, required this.deductions});
  factory ZakatOthers.fromJson(Json j) => ZakatOthers(
        part: ZakatPart.fromJson(j),
        available: j['available'] as bool? ?? false,
        items: [
          for (final i in j.list('items'))
            (key: i.str('key') ?? '', part: i.str('part') ?? '', label: i.str('label') ?? '', amount: i.money('amount'), deduction: i.str('kind') == 'deduction', included: i['included'] as bool? ?? false),
        ],
        assets: j.obj('totals').money('assets'),
        deductions: j.obj('totals').money('deductions'),
      );
  final ZakatPart part;
  final bool available;
  final List<ZakatOtherItem> items;
  final Money assets;
  final Money deductions;
}

class ZakatPreview {
  const ZakatPreview({required this.date, required this.hijriDate, required this.gold, required this.certificates, this.others, required this.goldValue, required this.certificatesHeld, required this.nisabValue, required this.nisabGrams, required this.nisabKarat, required this.nisabPrice, required this.nisabPriceDate, required this.nisabMode, required this.hawlStart, required this.hawlCompletesOn, required this.hawlState, required this.combinedBase, required this.calculatedAmount, required this.estimatedZakat, required this.warnings});
  factory ZakatPreview.fromJson(Json j) {
    final n = j.obj('nisab');
    final price = n['price'] as Json?;
    final h = j.obj('hawl');
    return ZakatPreview(
      date: j.day('date'),
      hijriDate: j.str('hijriDate') ?? '',
      gold: ZakatPart.fromJson(j.obj('gold')),
      certificates: ZakatPart.fromJson(j.obj('certificates')),
      others: j['others'] is Map ? ZakatOthers.fromJson(j.obj('others')) : null,
      goldValue: j.obj('gold').obj('totals').money('valuedTotal'),
      certificatesHeld: j.obj('certificates').obj('totals').money('principalHeld'),
      nisabValue: n.moneyOrNull('value'),
      nisabGrams: n.str('grams') ?? '',
      nisabKarat: n['karat'] as int? ?? 21,
      nisabPrice: price?.moneyOrNull('pricePerGram'),
      nisabPriceDate: price?.dayOrNull('date'),
      nisabMode: n.str('mode') ?? 'combined',
      hawlStart: h.dayOrNull('startDate'),
      hawlCompletesOn: h.dayOrNull('completesOn'),
      hawlState: h.str('state') ?? 'unknown',
      combinedBase: j.money('combinedBase'),
      calculatedAmount: j.money('calculatedAmount'),
      estimatedZakat: j.money('estimatedZakat'),
      warnings: [for (final w in (j['warnings'] as List? ?? const [])) '$w'],
    );
  }
  final DateTime date;
  final String hijriDate;
  final ZakatPart gold;
  final ZakatPart certificates;
  /// Null from a server before everything else could be chosen.
  final ZakatOthers? others;
  final Money goldValue;
  final Money certificatesHeld;
  final Money? nisabValue;
  final String nisabGrams;
  final int nisabKarat;
  final Money? nisabPrice;
  final DateTime? nisabPriceDate;
  final String nisabMode;
  final DateTime? hawlStart;
  final DateTime? hawlCompletesOn;
  final String hawlState;
  final Money combinedBase;
  final Money calculatedAmount;
  final Money estimatedZakat;
  final List<String> warnings;
}

class ZakatOverview {
  const ZakatOverview({required this.hawlStartDate, required this.includeGold, required this.includeCertificates, required this.extra, required this.calculations, required this.payments, required this.paid});
  factory ZakatOverview.fromJson(Json j) {
    final s = j.obj('settings');
    return ZakatOverview(
      hawlStartDate: s.dayOrNull('hawlStartDate'),
      includeGold: s['includeGold'] as bool? ?? true,
      includeCertificates: s['includeCertificates'] as bool? ?? true,
      extra: ZakatExtra.fromJson(s['extra'] is Map ? s.obj('extra') : const {}),
      calculations: [for (final c in j.list('calculations')) (id: c['id'] as int, date: c.day('date'), label: c.str('label'), status: c.str('status') ?? '', base: c.money('base'), estimatedZakat: c.money('estimatedZakat'), paid: c.money('paid'), remaining: c.money('remaining'))],
      payments: [for (final p in j.list('payments')) (id: p['id'] as int, date: p.day('date'), amount: p.money('amount'), notes: p.str('notes'))],
      paid: j.obj('totals').money('paid'),
    );
  }
  final DateTime? hawlStartDate;
  final bool includeGold;
  final bool includeCertificates;
  final ZakatExtra extra;
  final List<({int id, DateTime date, String? label, String status, Money base, Money estimatedZakat, Money paid, Money remaining})> calculations;
  final List<({int id, DateTime date, Money amount, String? notes})> payments;
  final Money paid;
}

/// What else is chosen into the zakat (the settings' `extra`): parts, wallets left out, asset categories.
class ZakatExtra {
  const ZakatExtra({this.parts = const [], this.excludedWallets = const [], this.assetCategories = const []});
  factory ZakatExtra.fromJson(Json j) => ZakatExtra(
        parts: [for (final p in (j['parts'] as List? ?? const [])) '$p'],
        excludedWallets: [for (final w in (j['excludedWallets'] as List? ?? const [])) (w as num).toInt()],
        assetCategories: [for (final c in (j['assetCategories'] as List? ?? const [])) '$c'],
      );
  final List<String> parts;
  final List<int> excludedWallets;
  final List<String> assetCategories;
  Json toJson() => {'parts': parts, 'excludedWallets': excludedWallets, 'assetCategories': assetCategories};
  ZakatExtra copyWith({List<String>? parts, List<int>? excludedWallets, List<String>? assetCategories}) =>
      ZakatExtra(parts: parts ?? this.parts, excludedWallets: excludedWallets ?? this.excludedWallets, assetCategories: assetCategories ?? this.assetCategories);
}

const zakatConfirmationKeys = ['nisabMaintained', 'debtsAndNeedsConsidered', 'goldForSaving', 'certificateTermsReviewed', 'returnsStillOwned'];
const zakatConfirmationLabels = {
  'nisabMaintained': 'بقي مالي فوق النصاب طوال الحول',
  'debtsAndNeedsConsidered': 'راعيت الديون والحاجات الأصلية',
  'goldForSaving': 'الذهب المحسوب للادخار أو الاستثمار وليس للزينة',
  'certificateTermsReviewed': 'راجعت نوع الشهادات وملكيتها وقيود السحب',
  'returnsStillOwned': 'العوائد المستلمة خلال الفترة ما زالت في ملكي',
};

// ---------------------------------------------------------------- repository

abstract class WealthRepository {
  Future<AssetsOverview> assets();
  Future<AssetDetail> asset(int id);
  Future<AssetPlanView> assetPlan(int id);
  Future<int> createAsset(Json body);
  Future<void> updateAsset(int id, Json body);
  Future<void> revalueAsset(int id, {required String value, required DateTime on, String? note});
  Future<void> sellAsset(int id, {required DateTime on, String? price});
  Future<void> unsellAsset(int id);
  Future<void> setAssetStatus(int id, String status);
  Future<void> payAsset(int id, Json body);
  Future<void> reverseAssetPayment(int id, int paymentId, String reason);
  Future<void> addAssetSeries(int id, Json body);
  Future<void> addAssetLine(int id, Json body);

  Future<CertificatesOverview> certificates();
  Future<Certificate> certificate(int id);
  Future<int> createCertificate(Json body);

  /// «تعديل الشهادة»: only the fields that changed (certificateUpdateSchema).
  Future<void> updateCertificate(int id, Json changes);
  Future<void> deleteCertificate(int id);
  Future<void> receiveReturn(int id, int returnId, Json body);
  Future<void> undoReturn(int id, int returnId);
  Future<void> redeem(int id, Json body);
  Future<void> undoRedeem(int id);

  Future<GoldOverview> gold(String metal);
  Future<void> buyGold(Json body);
  Future<void> deleteGold(int id);
  /// Edits a purchase (its metal stays; a piece partly sold keeps its karat and covers its sales — the server says so).
  Future<void> updateGold(int id, Json body);
  Future<void> sellGold(Json body);
  Future<void> deleteGoldSale(int id);
  /// Edits a sale (the piece it comes from stays).
  Future<void> updateGoldSale(int id, Json body);
  /// The calculator of one karat (24 unless said).
  Future<GoldCalculator> goldCalculator({int karat = 24});
  Future<void> addCalculatorRow(Json body);
  Future<void> updateCalculatorRow(int id, Json body);
  Future<void> deleteCalculatorRow(int id);

  Future<ZakatOverview> zakat();
  Future<ZakatPreview> zakatPreview(Map<String, bool> confirmations);
  Future<void> saveZakat(Map<String, bool> confirmations, String? label);
  Future<void> deleteZakat(int id);
  Future<void> addZakatPayment(Json body);
  Future<void> deleteZakatPayment(int id);

  /// «تعديل دفعة زكاة»: its date, amount and notes.
  Future<void> updateZakatPayment(int id, Json body);
  /// Save what counts for zakat (includeGold, includeCertificates, extra): a settings patch.
  Future<void> setZakatChoices(Json patch);
  Future<void> setHawlStart(DateTime? date);
}

class ApiWealthRepository implements WealthRepository {
  ApiWealthRepository(this._api);
  final ApiClient _api;

  Future<Json> _get(String path, [Map<String, Object?>? query]) async => await _api.get(path, query: query) as Json;

  @override
  Future<AssetsOverview> assets() => guardWrite(() async => AssetsOverview.fromJson(await _get('/assets')));
  @override
  Future<AssetDetail> asset(int id) => guardWrite(() async => AssetDetail.fromJson(await _get('/assets/$id')));
  @override
  Future<AssetPlanView> assetPlan(int id) => guardWrite(() async => AssetPlanView.fromJson(await _get('/assets/$id/plan')));
  @override
  Future<int> createAsset(Json body) => guardWrite(() async => ((await _api.post('/assets', body) as Json).obj('asset'))['id'] as int);
  @override
  Future<void> updateAsset(int id, Json body) => guardWrite(() => _api.put('/assets/$id', body));
  @override
  Future<void> revalueAsset(int id, {required String value, required DateTime on, String? note}) => guardWrite(() => _api.post('/assets/$id/valuations', {'value': value, 'valuedOn': isoDay(on), if (note != null && note.trim().isNotEmpty) 'note': note.trim()}));
  @override
  Future<void> sellAsset(int id, {required DateTime on, String? price}) => guardWrite(() => _api.post('/assets/$id/sell', {'soldOn': isoDay(on), 'salePrice': price}));
  @override
  Future<void> unsellAsset(int id) => guardWrite(() => _api.delete('/assets/$id/sell'));
  @override
  Future<void> setAssetStatus(int id, String status) => guardWrite(() => _api.put('/assets/$id/status', {'status': status}));
  @override
  Future<void> payAsset(int id, Json body) => guardWrite(() => _api.post('/assets/$id/payments', {...body, 'requestId': ApiClient.requestId()}));
  @override
  Future<void> reverseAssetPayment(int id, int paymentId, String reason) => guardWrite(() => _api.post('/assets/$id/payments/$paymentId/reverse', {'reason': reason}));
  @override
  Future<void> addAssetSeries(int id, Json body) => guardWrite(() => _api.post('/assets/$id/plan/series', body));
  @override
  Future<void> addAssetLine(int id, Json body) => guardWrite(() => _api.post('/assets/$id/plan/lines', body));

  @override
  Future<CertificatesOverview> certificates() => guardWrite(() async => CertificatesOverview.fromJson(await _get('/certificates')));
  @override
  Future<Certificate> certificate(int id) => guardWrite(() async => Certificate.fromJson(await _get('/certificates/$id')));
  @override
  Future<void> updateCertificate(int id, Json changes) => guardWrite(() => _api.patch('/certificates/$id', changes));

  @override
  Future<int> createCertificate(Json body) => guardWrite(() async => (await _api.post('/certificates', {...body, 'requestId': ApiClient.requestId()}) as Json)['id'] as int);
  @override
  Future<void> deleteCertificate(int id) => guardWrite(() => _api.delete('/certificates/$id'));
  @override
  Future<void> receiveReturn(int id, int returnId, Json body) => guardWrite(() => _api.post('/certificates/$id/returns/$returnId/receive', body));
  @override
  Future<void> undoReturn(int id, int returnId) => guardWrite(() => _api.delete('/certificates/$id/returns/$returnId/receive'));
  @override
  Future<void> redeem(int id, Json body) => guardWrite(() => _api.post('/certificates/$id/redeem', body));
  @override
  Future<void> undoRedeem(int id) => guardWrite(() => _api.delete('/certificates/$id/redeem'));

  @override
  Future<GoldOverview> gold(String metal) => guardWrite(() async => GoldOverview.fromJson(await _get('/gold', {'metal': metal})));
  @override
  Future<void> buyGold(Json body) => guardWrite(() => _api.post('/gold', {...body, 'requestId': ApiClient.requestId()}));
  @override
  Future<void> deleteGold(int id) => guardWrite(() => _api.delete('/gold/$id'));
  @override
  Future<void> updateGold(int id, Json body) => guardWrite(() => _api.patch('/gold/$id', body));
  @override
  Future<void> updateGoldSale(int id, Json body) => guardWrite(() => _api.patch('/gold/sales/$id', body));
  @override
  Future<void> sellGold(Json body) => guardWrite(() => _api.post('/gold/sales', {...body, 'requestId': ApiClient.requestId()}));
  @override
  Future<void> deleteGoldSale(int id) => guardWrite(() => _api.delete('/gold/sales/$id'));
  @override
  @override
  Future<GoldCalculator> goldCalculator({int karat = 24}) => guardWrite(() async => GoldCalculator.fromJson(await _get('/gold/calculator', {'karat': karat})));
  @override
  Future<void> addCalculatorRow(Json body) => guardWrite(() => _api.post('/gold/calculator', body));
  @override
  Future<void> updateCalculatorRow(int id, Json body) => guardWrite(() => _api.patch('/gold/calculator/$id', body));
  @override
  Future<void> deleteCalculatorRow(int id) => guardWrite(() => _api.delete('/gold/calculator/$id'));

  @override
  Future<ZakatOverview> zakat() => guardWrite(() async => ZakatOverview.fromJson(await _get('/zakat')));
  @override
  Future<ZakatPreview> zakatPreview(Map<String, bool> confirmations) => guardWrite(() async => ZakatPreview.fromJson(await _get('/zakat/preview', {for (final e in confirmations.entries) if (e.value) e.key: 'true'})));
  @override
  Future<void> saveZakat(Map<String, bool> confirmations, String? label) => guardWrite(() => _api.post('/zakat/calculations', {'confirmations': confirmations, if (label != null && label.trim().isNotEmpty) 'label': label.trim()}));
  @override
  Future<void> deleteZakat(int id) => guardWrite(() => _api.delete('/zakat/calculations/$id'));
  @override
  Future<void> addZakatPayment(Json body) => guardWrite(() => _api.post('/zakat/payments', body));
  @override
  Future<void> deleteZakatPayment(int id) => guardWrite(() => _api.delete('/zakat/payments/$id'));

  @override
  Future<void> updateZakatPayment(int id, Json body) => guardWrite(() => _api.patch('/zakat/payments/$id', body));
  @override
  Future<void> setZakatChoices(Json patch) => guardWrite(() => _api.put('/zakat/settings', patch));

  @override
  Future<void> setHawlStart(DateTime? date) => guardWrite(() => _api.put('/zakat/settings', {'hawlStartDate': date == null ? null : isoDay(date)}));
}

/// The demo build: no invented wealth figures.
class UnavailableWealthRepository implements WealthRepository {
  const UnavailableWealthRepository();
  @override
  Future<AssetsOverview> assets() async => throw serverOnly;
  @override
  Future<AssetDetail> asset(int id) async => throw serverOnly;
  @override
  Future<AssetPlanView> assetPlan(int id) async => throw serverOnly;
  @override
  Future<int> createAsset(Json body) async => throw serverOnly;
  @override
  Future<void> updateAsset(int id, Json body) async => throw serverOnly;
  @override
  Future<void> revalueAsset(int id, {required String value, required DateTime on, String? note}) async => throw serverOnly;
  @override
  Future<void> sellAsset(int id, {required DateTime on, String? price}) async => throw serverOnly;
  @override
  Future<void> unsellAsset(int id) async => throw serverOnly;
  @override
  Future<void> setAssetStatus(int id, String status) async => throw serverOnly;
  @override
  Future<void> payAsset(int id, Json body) async => throw serverOnly;
  @override
  Future<void> reverseAssetPayment(int id, int paymentId, String reason) async => throw serverOnly;
  @override
  Future<void> addAssetSeries(int id, Json body) async => throw serverOnly;
  @override
  Future<void> addAssetLine(int id, Json body) async => throw serverOnly;
  @override
  Future<CertificatesOverview> certificates() async => throw serverOnly;
  @override
  Future<Certificate> certificate(int id) async => throw serverOnly;
  @override
  Future<int> createCertificate(Json body) async => throw serverOnly;

  @override
  Future<void> updateCertificate(int id, Json changes) async => throw serverOnly;
  @override
  Future<void> deleteCertificate(int id) async => throw serverOnly;
  @override
  Future<void> receiveReturn(int id, int returnId, Json body) async => throw serverOnly;
  @override
  Future<void> undoReturn(int id, int returnId) async => throw serverOnly;
  @override
  Future<void> redeem(int id, Json body) async => throw serverOnly;
  @override
  Future<void> undoRedeem(int id) async => throw serverOnly;
  @override
  Future<GoldOverview> gold(String metal) async => throw serverOnly;
  @override
  Future<void> buyGold(Json body) async => throw serverOnly;
  @override
  Future<void> deleteGold(int id) async => throw serverOnly;
  @override
  Future<void> updateGold(int id, Json body) async => throw serverOnly;
  @override
  Future<void> updateGoldSale(int id, Json body) async => throw serverOnly;
  @override
  Future<void> sellGold(Json body) async => throw serverOnly;
  @override
  Future<void> deleteGoldSale(int id) async => throw serverOnly;
  @override
  @override
  Future<GoldCalculator> goldCalculator({int karat = 24}) async => throw serverOnly;
  @override
  Future<void> addCalculatorRow(Json body) async => throw serverOnly;
  @override
  Future<void> updateCalculatorRow(int id, Json body) async => throw serverOnly;
  @override
  Future<void> deleteCalculatorRow(int id) async => throw serverOnly;
  @override
  Future<ZakatOverview> zakat() async => throw serverOnly;
  @override
  Future<ZakatPreview> zakatPreview(Map<String, bool> confirmations) async => throw serverOnly;
  @override
  Future<void> saveZakat(Map<String, bool> confirmations, String? label) async => throw serverOnly;
  @override
  Future<void> deleteZakat(int id) async => throw serverOnly;
  @override
  Future<void> addZakatPayment(Json body) async => throw serverOnly;
  @override
  Future<void> deleteZakatPayment(int id) async => throw serverOnly;

  @override
  Future<void> updateZakatPayment(int id, Json body) async => throw serverOnly;

  @override
  Future<void> setZakatChoices(Json patch) async => throw serverOnly;
  @override
  Future<void> setHawlStart(DateTime? date) async => throw serverOnly;
}
