import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../server_repo.dart';

/// The advanced investment pages of the web app — intelligence (scanner,
/// signals, risk, decisions, news), market data and calendar, reports,
/// rewards, IPOs and rights, the Strategy Lab and the Thndr import. Every
/// indicator, score and figure is computed by the server from your records
/// and the configured market data; the app only shows them. No invented
/// prices and no investment advice: when data is missing, the server says
/// why and the screens say so.
class AdvancedInvestmentsRepository extends ServerRepo {
  const AdvancedInvestmentsRepository(super.api);

  // intelligence
  Future<Json> intelligence() => fetchObj('/investments/intelligence');
  Future<Json> scanner() => fetchObj('/investments/intelligence/scanner');
  Future<Json> signals(int assetId) => fetchObj('/investments/assets/$assetId/intelligence/signals');
  Future<Json> assetIntelligence(int assetId) => fetchObj('/investments/assets/$assetId/intelligence');
  Future<Json> news() => fetchObj('/investments/intelligence/news');
  Future<Json> risk(int portfolioId) => fetchObj('/investments/portfolios/$portfolioId/intelligence/risk');
  Future<Json> decisions(int portfolioId) => fetchObj('/investments/portfolios/$portfolioId/intelligence/decisions');

  // market data
  Future<List<Json>> benchmarks() => fetchList('/investments/benchmarks');
  Future<Json> dashboard() => fetchObj('/investments/dashboard');
  Future<Json> technical(int assetId) => fetchObj('/investments/assets/$assetId/technical');
  Future<Json> fundamentals(int assetId) => fetchObj('/investments/assets/$assetId/fundamentals');

  // calendar
  Future<List<Json>> calendar() => fetchList('/investments/calendar');
  Future<void> saveCalendarEvent(int? id, Json body) => id == null ? post('/investments/calendar/events', body) : put('/investments/calendar/events/$id', body);
  Future<void> deleteCalendarEvent(int id) => delete('/investments/calendar/events/$id');

  // reports
  Future<Json> annualReport(int year) => fetchObj('/investments/annual-report', query: {'year': year});
  Future<Json> performance(int portfolioId) => fetchObj('/investments/portfolios/$portfolioId/performance-report');

  // rewards
  Future<Json> rewards() => fetchObj('/investments/rewards');

  // IPOs & rights
  Future<Json> subscriptionsOverview() => fetchObj('/investments/subscriptions/overview');
  Future<List<Json>> offerings() => fetchList('/investments/offerings');
  Future<Json> offering(int id) => fetchObj('/investments/offerings/$id');
  Future<void> followCatalog(int catalogId) => post('/investments/offerings/catalog/$catalogId/follow');
  Future<int> saveOffering(int? id, Json body) async {
    final r = id == null ? await post('/investments/offerings', {...body, 'requestId': ApiClient.requestId()}) : await put('/investments/offerings/$id', body);
    return r is Json ? (r.intOrNull('offeringId') ?? r.intOrNull('id') ?? (r['offering'] as Json?)?.intOrNull('id') ?? id ?? 0) : (id ?? 0);
  }

  Future<void> deleteOffering(int id) => delete('/investments/offerings/$id');
  Future<void> offeringPhase(int id, String phase, String? reason) => post('/investments/offerings/$id/phase', {'phase': phase, 'reason': reason});
  Future<void> recordEntitlement(int offeringId, Json body) => post('/investments/offerings/$offeringId/entitlement', {...body, 'requestId': ApiClient.requestId()});
  Future<List<Json>> rights() => fetchList('/investments/rights');
  Future<Json> rightsPosition(int id) => fetchObj('/investments/rights/$id');

  /// A rights step: `sell`, `expire`, `adjust` (with a requestId) or `eligibility`.
  Future<void> rightsStep(int actionId, String step, Json body) => post('/investments/rights/$actionId/$step', {...body, if (step != 'eligibility') 'requestId': ApiClient.requestId()});
  Future<void> rightsTerms(int actionId, Json body) => put('/investments/rights/$actionId/terms', body);
  Future<void> voidRightsMovement(int movementId, String reason) => post('/investments/rights/movements/$movementId/void', {'reason': reason});

  // Applications (a record of what you applied for, paid, were allocated and got back; nothing is sent to a broker).
  static const _apps = '/investments/subscriptions/applications';
  Future<Json> application(int id) => fetchObj('$_apps/$id');
  Future<int> createApplication(Json body) async {
    final r = await post(_apps, {...body, 'requestId': ApiClient.requestId()});
    return r is Json ? r.intOr('applicationId') : 0;
  }

  Future<void> updateApplication(int id, Json body) => put('$_apps/$id', body);
  Future<void> deleteApplication(int id) => delete('$_apps/$id');

  /// An application step: submit, cancel, reject, payments, refunds, charges, allocations,
  /// allocation-final, allocation-final/undo, complete, reopen, review. Money steps carry a requestId.
  Future<void> applicationStep(int id, String step, [Json body = const {}]) =>
      post('$_apps/$id/$step', {...body, if (const {'payments', 'refunds', 'charges', 'allocations'}.contains(step)) 'requestId': ApiClient.requestId()});
  Future<void> undoApplicationCash(int id, int transactionId, String reason) => post('$_apps/$id/cash/$transactionId/undo', {'reason': reason});

  /// An allocation step: deliver (requestId), link, undo-delivery, void.
  Future<void> allocationStep(int allocationId, String step, Json body) =>
      post('/investments/subscriptions/allocations/$allocationId/$step', {...body, if (step == 'deliver') 'requestId': ApiClient.requestId()});

  // Strategy Lab
  Future<List<Json>> labSources() => fetchList('/strategy-lab/sources');
  Future<List<Json>> labInstruments() => fetchList('/strategy-lab/instruments');
  Future<List<Json>> labStrategies() => fetchList('/strategy-lab/strategies');
  Future<List<Json>> labExperiments() => fetchList('/strategy-lab/experiments');
  Future<Json> labExperiment(int id) => fetchObj('/strategy-lab/experiments/$id');
  Future<Json> runExperiment(Json body) async => (await post('/strategy-lab/experiments', body)) as Json;
  Future<void> deleteExperiment(int id) => delete('/strategy-lab/experiments/$id');
  Future<void> saveLabSource(int? id, Json body) => id == null ? post('/strategy-lab/sources', body) : put('/strategy-lab/sources/$id', body);
  Future<void> deleteLabSource(int id) => delete('/strategy-lab/sources/$id');
  Future<void> deleteLabInstrument(int id) => delete('/strategy-lab/instruments/$id');
  Future<List<Json>> labImports() => fetchList('/strategy-lab/imports');
  Future<void> undoLabImport(int id) => post('/strategy-lab/imports/$id/undo');

  /// A price file read by the server (nothing is written): its rows, rejected rows and each symbol's identity.
  Future<Json> previewPrices(List<int> bytes, Map<String, Object?> options) async => (await upload('/strategy-lab/imports/preview', bytes, query: options)) as Json;

  /// The same file (base64) with your decision for each symbol: the server reads and checks it again.
  Future<Json> confirmPrices(Json body) async => (await post('/strategy-lab/imports', {...body, 'requestId': ApiClient.requestId()})) as Json;
  Future<void> saveStrategy(int? id, Json body) => id == null ? post('/strategy-lab/strategies', body) : put('/strategy-lab/strategies/$id', body);
  Future<void> archiveStrategy(int id, bool archived) => post('/strategy-lab/strategies/$id/archive', {'archived': archived});
  Future<void> deleteStrategy(int id) => delete('/strategy-lab/strategies/$id');

  // Thndr import: a preview first (commit=false), then the import (commit=true).
  Future<Json> thndrPaste(int portfolioId, {required String orders, required String transactions, required bool commit}) async =>
      (await post('/investments/portfolios/$portfolioId/thndr/paste?commit=$commit', {'orders': orders, 'transactions': transactions, 'bonuses': <Object>[]})) as Json;
  Future<Json> thndrFile(int portfolioId, {required String fileName, required List<int> bytes, required bool commit}) async =>
      (await upload('/investments/portfolios/$portfolioId/thndr/file', bytes, query: {'fileName': fileName, 'commit': '$commit'})) as Json;
}

/// The label tables of packages/shared/src/investments (and the Strategy Lab), generated into
/// assets/invest_labels.json: `investLabel('DECISION_LABELS', 'hold')` → the Arabic label (a key for context.t).
class InvestLabels {
  static Map<String, Map<String, String>> _tables = const {};

  static Future<void> load([AssetBundle? bundle]) async {
    if (_tables.isNotEmpty) return;
    try {
      final j = jsonDecode(await (bundle ?? rootBundle).loadString('assets/invest_labels.json')) as Map<String, dynamic>;
      _tables = {for (final e in j.entries) e.key: {for (final v in (e.value as Map).entries) '${v.key}': '${v.value}'}};
    } catch (_) {}
  }

  static String of(String table, String? key) => key == null ? '—' : (_tables[table]?[key] ?? _extra[key] ?? key);

  /// The codes the web words in its components (risk.tsx, decisions.tsx), and the risk factors.
  static const _extra = {
    'no_holdings': 'لا توجد أسهم مملوكة',
    'no_prices': 'لا توجد أسهم مسعّرة',
    'sectors_unclassified': 'لم تُصنَّف كل الأسهم في قطاعات',
    'too_few_values': 'قيم مسجلة غير كافية',
    'too_few': 'قيم مسجلة غير كافية',
    'irregular_values': 'القيم المسجلة متباعدة وليست يومية',
    'too_few_prices': 'أسعار مسجلة غير كافية للفحص الفني',
    'no_volume': 'لا يوجد حجم تداول موثوق (يحتاج مزود أسعار)',
    'no_data': 'لا توجد بيانات',
    'no_volatility': 'لا يوجد تذبذب محسوب',
    'not_configured': 'مزود البيانات غير مُعدّ',
    'largest_weight': 'وزن أكبر سهم',
    'stock_warning': 'حد التنبيه للسهم',
    'stock_high': 'الحد المرتفع للسهم',
    'largest_sector_weight': 'وزن أكبر قطاع',
    'sector_warning': 'حد القطاع',
    'annualized': 'التذبذب السنوي',
    'observations': 'القيم المسجلة',
    'max_drawdown': 'أقصى تراجع',
    'unreliable_weight': 'حصة بدون سعر موثوق',
    'assessed_share': 'حصة الأسهم المفحوصة',
    'bearish_share': 'حصة ذات إشارات هابطة',
    'bearish_holdings': 'أسهم ذات إشارات هابطة',
    'worst_days': 'أيام بيع أكبر مركز',
    'concentration': 'التركّز',
    'sector': 'تركّز القطاع',
    'volatility': 'التذبذب',
    'drawdown': 'التراجع من أعلى إغلاق',
    'freshness': 'حداثة السعر',
    'technical': 'الإشارات الفنية',
    'liquidity': 'السيولة',
    'trend': 'الاتجاه (المتوسطان 20 و50)',
    'macd': 'MACD',
    'rsi': 'مؤشر القوة النسبية',
    'levels': 'الدعم والمقاومة',
    'volume': 'الحجم (OBV)',
    'signals': 'إشارات الماسح',
    'low': 'منخفض',
    'moderate': 'متوسط',
    'high': 'مرتفع',
    'critical': 'حرج',
    'insufficient': 'بيانات غير كافية',
    'bullish': 'صاعدة',
    'bearish': 'هابطة',
    'neutral': 'محايدة',
    'unavailable': 'غير متاح',
    'drawdown_ok': 'التراجع في الحدود',
    'concentration_ok': 'التركّز في الحدود',
  };
}
