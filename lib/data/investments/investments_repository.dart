import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart' show serverOnly;
import '../wallets/wallets_repository.dart';

// P4 — investment portfolios (Egyptian Exchange stocks, funds…): holdings at
// their weighted average cost, market value at the latest recorded price
// (yours, or the licensed provider's when the server has one), realized and
// unrealized results, dividends, the watchlist and investment goals. Every
// figure is the server's (packages/shared/src/investments).

const txTypeLabels = {'buy': 'شراء', 'sell': 'بيع', 'dividend': 'توزيعات أرباح', 'deposit': 'إيداع', 'withdrawal': 'سحب', 'fee': 'رسوم', 'tax': 'ضريبة'};
const assetTypeLabels = {'stock': 'سهم', 'fund': 'صندوق', 'etf': 'صندوق مؤشرات', 'other': 'أخرى'};

class PortfolioFigures {
  const PortfolioFigures({required this.value, required this.cash, required this.holdingsValue, required this.costBasis, required this.contributions, required this.withdrawals, required this.netInvested, required this.realized, required this.unrealized, required this.dividends, required this.feesPaid, required this.taxesPaid, required this.totalReturn, required this.returnPercent, required this.unpricedHoldings, required this.staleHoldings, required this.unpricedCost});
  factory PortfolioFigures.fromJson(Json j) => PortfolioFigures(
        value: j.moneyOrNull('value'),
        cash: j.money('cash'),
        holdingsValue: j.money('holdingsValue'),
        costBasis: j.money('costBasis'),
        contributions: j.money('contributions'),
        withdrawals: j.money('withdrawals'),
        netInvested: j.money('netInvested'),
        realized: j.money('realized'),
        unrealized: j.money('unrealized'),
        dividends: j.money('dividends'),
        feesPaid: j.money('feesPaid'),
        taxesPaid: j.money('taxesPaid'),
        totalReturn: j.moneyOrNull('totalReturn'),
        returnPercent: j.str('returnPercent'),
        unpricedHoldings: j['unpricedHoldings'] as int? ?? 0,
        staleHoldings: j['staleHoldings'] as int? ?? 0,
        unpricedCost: j.money('unpricedCost'),
      );
  final Money? value;
  final Money cash;
  final Money holdingsValue;
  final Money costBasis;
  final Money contributions;
  final Money withdrawals;
  final Money netInvested;
  final Money realized;
  final Money unrealized;
  final Money dividends;
  final Money feesPaid;
  final Money taxesPaid;
  final Money? totalReturn;
  final String? returnPercent;
  final int unpricedHoldings;
  final int staleHoldings;
  final Money unpricedCost;
}

class PortfolioSummary {
  const PortfolioSummary({required this.id, required this.name, required this.status, required this.figures, required this.openHoldings});
  factory PortfolioSummary.fromJson(Json j) => PortfolioSummary(id: j.obj('portfolio')['id'] as int, name: j.obj('portfolio').str('name') ?? '', status: j.obj('portfolio').str('status') ?? 'active', figures: PortfolioFigures.fromJson(j.obj('figures')), openHoldings: j['openHoldings'] as int? ?? 0);
  final int id;
  final String name;
  final String status;
  final PortfolioFigures figures;
  final int openHoldings;
}

class InvestmentsOverview {
  const InvestmentsOverview({required this.portfolios, required this.value, required this.costBasis, required this.holdingsValue, required this.realized, required this.unrealized, required this.dividends, required this.cash, required this.totalReturn, required this.returnPercent, required this.netInvested, required this.marketState});
  factory InvestmentsOverview.fromJson(Json j) {
    final t = j.obj('totals');
    return InvestmentsOverview(
      portfolios: [for (final p in j.list('portfolios')) PortfolioSummary.fromJson(p)],
      value: t.money('value'),
      costBasis: t.money('costBasis'),
      holdingsValue: t.money('holdingsValue'),
      realized: t.money('realized'),
      unrealized: t.money('unrealized'),
      dividends: t.money('dividends'),
      cash: t.money('cash'),
      totalReturn: t.money('totalReturn'),
      returnPercent: t.str('returnPercent'),
      netInvested: t.money('netInvested'),
      marketState: (j['market'] as Json?)?.str('state') ?? 'not_configured',
    );
  }
  final List<PortfolioSummary> portfolios;
  final Money value;
  final Money costBasis;
  final Money holdingsValue;
  final Money realized;
  final Money unrealized;
  final Money dividends;
  final Money cash;
  final Money totalReturn;
  final String? returnPercent;
  final Money netInvested;
  final String marketState;
}

class Holding {
  const Holding({required this.assetId, required this.name, required this.symbol, required this.sector, required this.quantity, required this.averageCost, required this.costBasis, required this.price, required this.priceDate, required this.priceSource, this.autoSource, required this.stale, required this.marketValue, required this.unrealized, required this.unrealizedPercent, required this.realized, required this.dividends, required this.open});
  factory Holding.fromJson(Json j) {
    final price = j['price'] as Json?;
    final a = j.obj('asset');
    return Holding(
      assetId: j['assetId'] as int,
      name: a.str('name') ?? '',
      symbol: a.str('symbol'),
      sector: a.str('sector'),
      quantity: j.str('quantity') ?? '0',
      averageCost: j.str('averageCost'),
      costBasis: j.money('costBasis'),
      price: price?.str('price'),
      priceDate: price?.dayOrNull('date'),
      priceSource: price?.str('source'),
      autoSource: (a['autoPrices'] as Json?)?.str('source'),
      stale: price?['stale'] as bool? ?? false,
      marketValue: j.moneyOrNull('marketValue'),
      unrealized: j.moneyOrNull('unrealized'),
      unrealizedPercent: j.str('unrealizedPercent'),
      realized: j.money('realized'),
      dividends: j.money('dividends'),
      open: j['open'] as bool? ?? false,
    );
  }
  final int assetId;
  final String name;
  final String? symbol;
  final String? sector;
  final String quantity;
  final String? averageCost;
  final Money costBasis;
  final String? price;
  final DateTime? priceDate;
  final String? priceSource;
  /// A listed stock whose prices arrive automatically: the service that reads them (null = priced by hand).
  final String? autoSource;
  final bool stale;
  final Money? marketValue;
  final Money? unrealized;
  final String? unrealizedPercent;
  final Money realized;
  final Money dividends;
  final bool open;
}

class InvestmentTx {
  const InvestmentTx({required this.id, required this.assetId, required this.assetName, required this.type, required this.date, required this.quantity, required this.unitPrice, required this.gross, required this.fees, required this.taxes, required this.net, required this.walletName, required this.reversedAt, required this.reversalReason, required this.notes});
  factory InvestmentTx.fromJson(Json j) => InvestmentTx(
        id: j['id'] as int,
        assetId: j['assetId'] as int?,
        assetName: j.str('assetName'),
        type: j['type'] as String,
        date: j.day('tradeDate'),
        quantity: j.str('quantity'),
        unitPrice: j.str('unitPrice'),
        gross: j.money('grossAmount'),
        fees: j.money('fees'),
        taxes: j.money('taxes'),
        net: j.money('netAmount'),
        walletName: j.str('walletName'),
        reversedAt: j.timeOrNull('reversedAt'),
        reversalReason: j.str('reversalReason'),
        notes: j.str('notes'),
      );
  final int id;
  final int? assetId;
  final String? assetName;
  final String type;
  final DateTime date;
  final String? quantity;
  final String? unitPrice;
  final Money gross;
  final Money fees;
  final Money taxes;
  final Money net;
  final String? walletName;
  final DateTime? reversedAt;
  final String? reversalReason;
  final String? notes;

  bool get reversed => reversedAt != null;
}

class PortfolioDetail {
  const PortfolioDetail({required this.id, required this.name, required this.description, required this.status, required this.figures, required this.holdings, required this.assets, required this.transactions, required this.allocation, required this.cashWeight, required this.available, required this.pending});
  factory PortfolioDetail.fromJson(Json j) {
    final p = j.obj('portfolio');
    final alloc = j['allocation'] as Json?;
    final settle = j['settlement'] as Json?;
    return PortfolioDetail(
      id: p['id'] as int,
      name: p.str('name') ?? '',
      description: p.str('description'),
      status: p.str('status') ?? 'active',
      figures: PortfolioFigures.fromJson(j.obj('figures')),
      holdings: [for (final h in j.list('holdings')) Holding.fromJson(h)],
      assets: [for (final a in j.list('assets')) (id: a['id'] as int, name: a.str('name') ?? '', symbol: a.str('symbol'), sector: a.str('sector'), type: a.str('assetType') ?? 'stock', auto: a['autoPrices'] != null)],
      transactions: [for (final t in j.list('transactions')) InvestmentTx.fromJson(t)],
      allocation: alloc == null || alloc['available'] != true ? const [] : [for (final i in alloc.list('items')) (assetId: i['assetId'] as int, name: i.str('name') ?? '', value: i.money('value'), weight: i.str('weight') ?? '0')],
      cashWeight: alloc?.str('cashWeight'),
      available: settle?.moneyOrNull('available'),
      pending: settle?.moneyOrNull('pending'),
    );
  }
  final int id;
  final String name;
  final String? description;
  final String status;
  final PortfolioFigures figures;
  final List<Holding> holdings;
  /// [auto]: its prices arrive automatically (a listed stock), so it takes no typed price.
  final List<({int id, String name, String? symbol, String? sector, String type, bool auto})> assets;
  final List<InvestmentTx> transactions;
  final List<({int assetId, String name, Money value, String weight})> allocation;
  final String? cashWeight;
  final Money? available;
  final Money? pending;
}

class PriceHistory {
  const PriceHistory({required this.points, required this.trades, required this.averageCost});
  factory PriceHistory.fromJson(Json j) => PriceHistory(
        points: [for (final p in j.list('points')) (date: p.day('date'), price: Money.parse(p['price'] as String), source: p.str('source') ?? 'manual')],
        trades: [for (final t in j.list('trades')) (date: t.day('date'), type: t['type'] as String, quantity: t.str('quantity') ?? '', unitPrice: t.str('unitPrice') ?? '')],
        averageCost: j.str('averageCost'),
      );
  final List<({DateTime date, Money price, String source})> points;
  final List<({DateTime date, String type, String quantity, String unitPrice})> trades;
  final String? averageCost;
}

class DividendEntry {
  const DividendEntry({required this.status, required this.assetName, required this.symbol, required this.gross, required this.net, required this.paymentDate, required this.transactionId});
  factory DividendEntry.fromJson(Json j) => DividendEntry(status: j['status'] as String, assetName: j.str('assetName'), symbol: j.str('symbol'), gross: j.money('gross'), net: j.money('net'), paymentDate: j.dayOrNull('paymentDate'), transactionId: j['transactionId'] as int?);
  final String status;
  final String? assetName;
  final String? symbol;
  final Money gross;
  final Money net;
  final DateTime? paymentDate;
  final int? transactionId;
}

class Dividends {
  const Dividends({required this.entries, required this.receivedNet, required this.receivedCount, required this.pendingNet});
  factory Dividends.fromJson(Json j) {
    final s = j.obj('summary');
    final pending = s.obj('pending');
    var pend = Money.zero;
    for (final k in ['expected', 'announced', 'confirmed']) {
      pend = pend + (pending[k] as Json).money('net');
    }
    return Dividends(entries: [for (final e in j.list('entries')) DividendEntry.fromJson(e)], receivedNet: s.obj('received').money('net'), receivedCount: s.obj('received')['count'] as int, pendingNet: pend);
  }
  final List<DividendEntry> entries;
  final Money receivedNet;
  final int receivedCount;
  final Money pendingNet;
}

class RealizedSale {
  const RealizedSale({required this.portfolioName, required this.assetName, required this.symbol, required this.date, required this.quantity, required this.unitPrice, required this.proceeds, required this.costOfSold, required this.averageCost, required this.realized, required this.returnPercent, required this.fees});
  factory RealizedSale.fromJson(Json j) => RealizedSale(
        portfolioName: j.str('portfolioName') ?? '',
        assetName: j.str('assetName') ?? '',
        symbol: j.str('symbol'),
        date: j.day('date'),
        quantity: j.str('quantity') ?? '',
        unitPrice: j.str('unitPrice') ?? '',
        proceeds: j.money('proceeds'),
        costOfSold: j.money('costOfSold'),
        averageCost: j.str('averageCost') ?? '',
        realized: j.money('realized'),
        returnPercent: j.str('returnPercent'),
        fees: j.money('fees'),
      );
  final String portfolioName;
  final String assetName;
  final String? symbol;
  final DateTime date;
  final String quantity;
  final String unitPrice;
  final Money proceeds;
  final Money costOfSold;
  final String averageCost;
  final Money realized;
  final String? returnPercent;
  final Money fees;
}

class RealizedReport {
  const RealizedReport({required this.rows, required this.profit, required this.loss, required this.net, required this.proceeds, required this.costOfSold, required this.fees, required this.returnPercent});
  factory RealizedReport.fromJson(Json j) {
    final t = j.obj('summary').obj('totals');
    return RealizedReport(rows: [for (final r in j.list('rows')) RealizedSale.fromJson(r)], profit: t.money('profit'), loss: t.money('loss'), net: t.money('net'), proceeds: t.money('proceeds'), costOfSold: t.money('costOfSold'), fees: t.money('fees'), returnPercent: t.str('returnPercent'));
  }
  final List<RealizedSale> rows;
  final Money profit;
  final Money loss;
  final Money net;
  final Money proceeds;
  final Money costOfSold;
  final Money fees;
  final String? returnPercent;
}

/// One listed stock in «السوق اليوم» (web /investments/market): its latest price against the close before it.
class MarketStock {
  const MarketStock({required this.symbol, required this.nameAr, required this.nameEn, required this.sector, required this.industry, required this.price, required this.previousClose, required this.change, required this.changePercent, required this.volume, required this.date, required this.time, required this.held});
  factory MarketStock.fromJson(Json j) => MarketStock(
        symbol: j['symbol'] as String,
        nameAr: j.str('nameAr'),
        nameEn: j.str('nameEn'),
        sector: j.str('sector'),
        industry: j.str('industry'),
        price: j.str('price') ?? '0',
        previousClose: j.str('previousClose'),
        change: j.str('change'),
        changePercent: j.str('changePercent'),
        volume: j.str('volume'),
        date: j.day('date'),
        time: j.str('time'),
        held: j['held'] == true,
      );
  final String symbol;
  final String? nameAr;
  final String? nameEn;
  final String? sector;
  final String? industry;
  final String price;
  final String? previousClose;
  final String? change;
  final String? changePercent;
  final String? volume;
  final DateTime date;
  /// The reading's Cairo time, or null for the day's close.
  final String? time;
  final bool held;
  String get name => nameAr ?? nameEn ?? symbol;
}

/// An index in «السوق اليوم».
class MarketIndexToday {
  const MarketIndexToday({required this.id, required this.name, required this.price, required this.changePercent, required this.date, required this.time});
  factory MarketIndexToday.fromJson(Json j) => MarketIndexToday(id: j['id'] as String, name: j.str('name') ?? '', price: j.str('price') ?? '0', changePercent: j.str('changePercent'), date: j.day('date'), time: j.str('time'));
  final String id;
  final String name;
  final String price;
  final String? changePercent;
  final DateTime date;
  final String? time;
}

/// The market today: every listed stock and the automatic indices, with the source and when it last answered.
class MarketToday {
  const MarketToday({required this.source, required this.fetchedAt, required this.delayMinutes, required this.stocks, required this.indices});
  factory MarketToday.fromJson(Json j) => MarketToday(
        source: j.str('source'),
        fetchedAt: j.timeOrNull('fetchedAt'),
        delayMinutes: (j['delayMinutes'] as num?)?.toInt() ?? 15,
        stocks: [for (final s in j.list('stocks')) MarketStock.fromJson(s)],
        indices: [for (final i in j.list('indices')) MarketIndexToday.fromJson(i)],
      );
  final String? source;
  final DateTime? fetchedAt;
  final int delayMinutes;
  final List<MarketStock> stocks;
  final List<MarketIndexToday> indices;
}

/// A stock of the list found when adding one (web: the same search in «إضافة سهم»).
typedef SecurityHit = ({int id, String symbol, String name, String? industry});

class WatchRow {
  const WatchRow({required this.assetId, required this.portfolioId, required this.portfolioName, required this.name, required this.symbol, required this.kind, required this.price, required this.priceDate, required this.dayChange, required this.monthChange, required this.lastSalePrice, required this.sinceSale});
  factory WatchRow.fromJson(Json j) {
    final p = j['price'] as Json?;
    final s = j['lastSale'] as Json?;
    return WatchRow(
      assetId: j['assetId'] as int,
      portfolioId: j['portfolioId'] as int,
      portfolioName: j.str('portfolioName') ?? '',
      name: j.str('name') ?? '',
      symbol: j.str('symbol'),
      kind: j['kind'] as String,
      price: p?.str('price'),
      priceDate: p?.dayOrNull('date'),
      dayChange: j.str('dayChange'),
      monthChange: j.str('monthChange'),
      lastSalePrice: s?.str('price'),
      sinceSale: j.str('sinceSale'),
    );
  }
  final int assetId;
  final int portfolioId;
  final String portfolioName;
  final String name;
  final String? symbol;
  final String kind;
  final String? price;
  final DateTime? priceDate;
  final String? dayChange;
  final String? monthChange;
  final String? lastSalePrice;
  final String? sinceSale;
}

const goalTypes = ['portfolio_value', 'combined_value', 'realized_profit', 'dividend_income'];
const goalTypeLabels = {'portfolio_value': 'قيمة محفظة', 'combined_value': 'قيمة عدة محافظ مجتمعة', 'realized_profit': 'أرباح محققة من البيع', 'dividend_income': 'دخل توزيعات'};
const dividendPeriods = ['monthly_average', 'trailing_12m', 'calendar_year', 'since_start'];
const dividendPeriodLabels = {'monthly_average': 'متوسط شهري (آخر 12 شهراً ÷ 12)', 'trailing_12m': 'إجمالي آخر 12 شهراً', 'calendar_year': 'إجمالي السنة الحالية', 'since_start': 'إجمالي منذ تاريخ البدء'};

class InvestmentGoal {
  const InvestmentGoal({required this.id, required this.name, required this.goalType, required this.target, required this.targetDate, required this.startDate, required this.dividendPeriod, required this.state, required this.status, required this.portfolios, required this.allPortfolios, required this.current, required this.remaining, required this.percent, required this.bar, required this.reached, required this.basis, required this.caveats, required this.notes});
  factory InvestmentGoal.fromJson(Json j) {
    final p = j.obj('progress');
    return InvestmentGoal(
      id: j['id'] as int,
      name: j.str('name') ?? '',
      goalType: j['goalType'] as String,
      target: j.money('targetAmount'),
      targetDate: j.dayOrNull('targetDate'),
      startDate: j.dayOrNull('startDate'),
      dividendPeriod: j.str('dividendPeriod'),
      state: j['state'] as String,
      status: j['status'] as String,
      portfolios: [for (final x in j.list('portfolios')) (id: x['id'] as int, name: x.str('name') ?? '')],
      allPortfolios: j['allPortfolios'] as bool? ?? false,
      current: p.moneyOrNull('current'),
      remaining: p.moneyOrNull('remaining'),
      percent: p.str('percent'),
      bar: (p['bar'] as num?)?.toDouble() ?? 0,
      reached: p['reached'] as bool? ?? false,
      basis: j.str('basis') ?? '',
      caveats: [for (final c in (j['caveats'] as List? ?? const [])) '$c'],
      notes: j.str('notes'),
    );
  }
  final int id;
  final String name;
  final String goalType;
  final Money target;
  final DateTime? targetDate;
  final DateTime? startDate;
  final String? dividendPeriod;
  final String state;
  final String status;
  final List<({int id, String name})> portfolios;
  final bool allPortfolios;
  final Money? current;
  final Money? remaining;
  final String? percent;

  /// 0–100, for drawing the bar only (the server's own figure; never a money amount).
  final double bar;
  final bool reached;
  final String basis;
  final List<String> caveats;
  final String? notes;
}

abstract class InvestmentsRepository {
  Future<InvestmentsOverview> overview();
  Future<PortfolioDetail> portfolio(int id);
  Future<int> createPortfolio(Json body);
  Future<void> updatePortfolio(int id, Json body);
  Future<void> setPortfolioStatus(int id, String status);
  Future<void> deletePortfolio(int id);
  Future<int> addStock(int portfolioId, Json body);
  Future<void> deleteStock(int assetId);
  Future<void> record(int portfolioId, Json body);
  Future<void> reverse(int txId, String reason);
  Future<void> setPrice(int assetId, {required String price, required DateTime date});
  Future<PriceHistory> priceHistory(int assetId);
  Future<Dividends> dividends(int portfolioId);
  Future<RealizedReport> realized();
  Future<List<WatchRow>> watchlist();
  Future<MarketToday> marketToday();
  Future<List<SecurityHit>> searchSecurities(String q);
  Future<List<InvestmentGoal>> goals();
  Future<void> saveGoal(int? id, Json body);
  Future<void> goalAction(int id, String action);
  Future<void> deleteGoal(int id);
}

class ApiInvestmentsRepository implements InvestmentsRepository {
  ApiInvestmentsRepository(this._api);
  final ApiClient _api;

  Future<Json> _get(String path, [Map<String, Object?>? query]) async => await _api.get(path, query: query) as Json;

  @override
  Future<InvestmentsOverview> overview() => guardWrite(() async => InvestmentsOverview.fromJson(await _get('/investments')));
  @override
  Future<PortfolioDetail> portfolio(int id) => guardWrite(() async => PortfolioDetail.fromJson(await _get('/investments/portfolios/$id')));
  @override
  Future<int> createPortfolio(Json body) => guardWrite(() async => ((await _api.post('/investments/portfolios', {...body, 'requestId': ApiClient.requestId()}) as Json).obj('portfolio'))['id'] as int);
  @override
  Future<void> updatePortfolio(int id, Json body) => guardWrite(() => _api.put('/investments/portfolios/$id', body));
  @override
  Future<void> setPortfolioStatus(int id, String status) => guardWrite(() => _api.post('/investments/portfolios/$id/status', {'status': status}));
  @override
  Future<void> deletePortfolio(int id) => guardWrite(() => _api.delete('/investments/portfolios/$id'));
  @override
  Future<int> addStock(int portfolioId, Json body) => guardWrite(() async => (await _api.post('/investments/portfolios/$portfolioId/assets', body) as Json)['assetId'] as int);
  @override
  Future<void> deleteStock(int assetId) => guardWrite(() => _api.delete('/investments/assets/$assetId'));
  @override
  Future<void> record(int portfolioId, Json body) => guardWrite(() => _api.post('/investments/portfolios/$portfolioId/transactions', {...body, 'requestId': ApiClient.requestId()}));
  @override
  Future<void> reverse(int txId, String reason) => guardWrite(() => _api.post('/investments/transactions/$txId/reverse', {'reason': reason}));
  @override
  Future<void> setPrice(int assetId, {required String price, required DateTime date}) => guardWrite(() => _api.put('/investments/assets/$assetId/price', {'price': price, 'priceDate': isoDay(date), 'requestId': ApiClient.requestId()}));
  @override
  Future<PriceHistory> priceHistory(int assetId) => guardWrite(() async => PriceHistory.fromJson(await _get('/investments/assets/$assetId/price-history')));
  @override
  Future<Dividends> dividends(int portfolioId) => guardWrite(() async => Dividends.fromJson(await _get('/investments/portfolios/$portfolioId/dividends')));
  @override
  Future<RealizedReport> realized() => guardWrite(() async => RealizedReport.fromJson(await _get('/investments/realized')));
  @override
  Future<List<WatchRow>> watchlist() => guardWrite(() async => [for (final r in (await _get('/investments/watchlist')).list('rows')) WatchRow.fromJson(r)]);
  @override
  Future<MarketToday> marketToday() => guardWrite(() async => MarketToday.fromJson(await _get('/investments/market-today')));
  @override
  Future<List<SecurityHit>> searchSecurities(String q) => guardWrite(() async => [
        for (final s in (await _get('/investments/securities', {'q': q})).list('results'))
          (id: s['id'] as int, symbol: s['symbol'] as String, name: s.str('nameAr') ?? s.str('nameEn') ?? s['symbol'] as String, industry: s.str('industry')),
      ]);
  @override
  Future<List<InvestmentGoal>> goals() => guardWrite(() async => [for (final g in (await _api.get('/investments/goals') as List).cast<Json>()) InvestmentGoal.fromJson(g)]);
  @override
  Future<void> saveGoal(int? id, Json body) => guardWrite(() => id == null ? _api.post('/investments/goals', body) : _api.put('/investments/goals/$id', body));
  @override
  Future<void> goalAction(int id, String action) => guardWrite(() => _api.post('/investments/goals/$id/action', {'action': action}));
  @override
  Future<void> deleteGoal(int id) => guardWrite(() => _api.delete('/investments/goals/$id'));
}

/// The demo build: no invented investment figures.
class UnavailableInvestmentsRepository implements InvestmentsRepository {
  const UnavailableInvestmentsRepository();
  @override
  Future<InvestmentsOverview> overview() async => throw serverOnly;
  @override
  Future<PortfolioDetail> portfolio(int id) async => throw serverOnly;
  @override
  Future<int> createPortfolio(Json body) async => throw serverOnly;
  @override
  Future<void> updatePortfolio(int id, Json body) async => throw serverOnly;
  @override
  Future<void> setPortfolioStatus(int id, String status) async => throw serverOnly;
  @override
  Future<void> deletePortfolio(int id) async => throw serverOnly;
  @override
  Future<int> addStock(int portfolioId, Json body) async => throw serverOnly;
  @override
  Future<void> deleteStock(int assetId) async => throw serverOnly;
  @override
  Future<void> record(int portfolioId, Json body) async => throw serverOnly;
  @override
  Future<void> reverse(int txId, String reason) async => throw serverOnly;
  @override
  Future<void> setPrice(int assetId, {required String price, required DateTime date}) async => throw serverOnly;
  @override
  Future<PriceHistory> priceHistory(int assetId) async => throw serverOnly;
  @override
  Future<Dividends> dividends(int portfolioId) async => throw serverOnly;
  @override
  Future<RealizedReport> realized() async => throw serverOnly;
  @override
  Future<List<WatchRow>> watchlist() async => throw serverOnly;
  @override
  Future<MarketToday> marketToday() async => throw serverOnly;
  @override
  Future<List<SecurityHit>> searchSecurities(String q) async => const [];
  @override
  Future<List<InvestmentGoal>> goals() async => throw serverOnly;
  @override
  Future<void> saveGoal(int? id, Json body) async => throw serverOnly;
  @override
  Future<void> goalAction(int id, String action) async => throw serverOnly;
  @override
  Future<void> deleteGoal(int id) async => throw serverOnly;
}
