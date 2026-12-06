import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../data/insights/insights_repository.dart';
import '../wealth/kit.dart';

// The server sends what it found as a code and its figures; the app words them
// here, in Arabic or English. Amounts go through moneyLabel (hidden amounts stay hidden).

String _m(BuildContext c, Params p, String key) {
  final v = paramMoney(p, key);
  return v == null ? '—' : moneyLabel(c, v);
}

String _date(BuildContext c, Object? iso) => iso is String && iso.length >= 10 ? c.longDate(DateTime.parse(iso.substring(0, 10))) : '';

const frequencyLabels = {'weekly': 'أسبوعي', 'biweekly': 'كل أسبوعين', 'monthly': 'شهري'};

/// A highlight of the weekly / monthly summary.
String highlightText(BuildContext c, Highlight h) {
  final p = h.params;
  switch (h.code) {
    case 'expenses_up':
    case 'expenses_down':
      final drivers = (p['drivers'] as List? ?? const []).where((e) => '$e'.isNotEmpty).join(c.isEnglish ? ', ' : '، ');
      final base = c.t(h.code == 'expenses_up' ? 'إنفاقك أعلى بـ {0}{1} عن الفترة السابقة' : 'إنفاقك أقل بـ {0}{1} عن الفترة السابقة', [_m(c, p, 'amount'), p['percent'] == null ? '' : ' (${p['percent']}%)']);
      return drivers.isEmpty ? base : '$base — ${c.t('أكثر ما غيّره: {0}', [drivers])}';
    case 'income_up':
      return c.t('دخلك أعلى بـ {0} ({1}%)', [_m(c, p, 'amount'), paramText(p, 'percent')]);
    case 'income_down':
      return c.t('دخلك أقل بـ {0} ({1}%)', [_m(c, p, 'amount'), paramText(p, 'percent')]);
    case 'net_negative':
      return c.t('مصروفاتك تجاوزت دخلك في هذه الفترة بـ {0}', [moneyLabel(c, -(paramMoney(p, 'net') ?? Money.zero))]);
    case 'savings_rate':
      return c.t('معدل الادخار حتى الآن {0}%', [paramText(p, 'percent')]);
    case 'largest_expense':
      return c.t('أكبر مصروف: {0} في «{1}» يوم {2}', [_m(c, p, 'amount'), p['description'] ?? p['category'] ?? '', _date(c, p['date'])]);
    case 'anomalies':
      return c.t('عمليات غير معتادة تستحق المراجعة: {0}', [paramText(p, 'count')]);
    case 'upcoming':
      return c.t('مدفوعات مستحقة خلال {0} أيام: {1} بإجمالي {2}', [paramText(p, 'days'), paramText(p, 'count'), _m(c, p, 'amount')]);
    case 'over_budget':
      return c.t('تصنيفات تجاوزت ميزانيتها: {0}', [(p['names'] as List? ?? const []).join(c.isEnglish ? ', ' : '، ')]);
  }
  return h.code;
}

/// Why an anomaly was raised.
String anomalyReason(BuildContext c, Anomaly a) {
  final r = a.reason;
  switch (r['code']) {
    case 'unusual_expense':
      return c.t('{0} أضعاف المعتاد في «{1}» ({2}) — مقارنة بـ {3} مصروفاً سابقاً؛ الحد {4}.', [paramText(r, 'times'), a.categoryName ?? '', _m(c, r, 'typical'), paramText(r, 'history'), _m(c, r, 'threshold')]);
    case 'category_spike':
      return c.t('هذا الشهر حتى يوم {0}: أعلى بنسبة {1}% من متوسط نفس الأيام في آخر {2} شهور ({3}).', [paramText(r, 'day'), paramText(r, 'increasePercent'), paramText(r, 'months'), _m(c, r, 'baseline')]);
    case 'possible_duplicate':
      return c.t('مصروفان بنفس المبلغ والتصنيف والمحفظة خلال {0} يوم — هل سُجل مرتين؟', [paramText(r, 'days')]);
  }
  return '';
}

String anomalyTitle(BuildContext c, String kind) => c.t(switch (kind) { 'unusual_expense' => 'مصروف غير معتاد', 'category_spike' => 'تغير مفاجئ في الإنفاق', 'possible_duplicate' => 'عملية مكررة محتملة', _ => kind });

/// A smart alert's title and line.
(String, String) alertText(BuildContext c, SmartAlert a) {
  final p = a.params;
  switch (a.kind) {
    case 'low_balance':
      return (c.t('رصيد منخفض'), c.t('«{0}»: {1} — أقل من الحد الذي حددته ({2}).', [paramText(p, 'wallet'), _m(c, p, 'balance'), _m(c, p, 'threshold')]));
    case 'forecast_shortfall':
      return (c.t('توقع نقص في السيولة'), c.t('بحسب مواعيدك ومتوسط إنفاقك قد ينخفض رصيد محافظك تحت الصفر يوم {0} ({1}).', [_date(c, p['date']), _m(c, p, 'balance')]));
    case 'category_spike':
      return (c.t('تغير في الإنفاق'), c.t('«{0}» هذا الشهر {1}، أعلى بنسبة {2}% من المعتاد لنفس الأيام ({3}).', [paramText(p, 'category'), _m(c, p, 'amount'), paramText(p, 'percent'), _m(c, p, 'baseline')]));
    case 'unusual_expense':
      return (c.t('مصروف غير معتاد'), c.t('{0} في «{1}» يساوي {2} أضعاف المعتاد ({3}).', [_m(c, p, 'amount'), paramText(p, 'category'), paramText(p, 'times'), _m(c, p, 'typical')]));
    case 'possible_duplicate':
      return (c.t('عملية مكررة محتملة'), c.t('مصروفان بنفس المبلغ {0} في «{1}» من «{2}». راجعهما.', [_m(c, p, 'amount'), paramText(p, 'category'), paramText(p, 'wallet')]));
    case 'over_budget':
      return (c.t('تجاوز الميزانية'), c.t('«{0}»: {1} من ميزانية {2} ({3}%).', [paramText(p, 'category'), _m(c, p, 'actual'), _m(c, p, 'budget'), paramText(p, 'percent')]));
    case 'near_budget':
      return (c.t('قرب حد الميزانية'), c.t('«{0}»: {1} من ميزانية {2} ({3}%).', [paramText(p, 'category'), _m(c, p, 'actual'), _m(c, p, 'budget'), paramText(p, 'percent')]));
    case 'certificate':
      return (
        c.t(paramText(p, 'source') == 'certificate_maturity' ? 'استحقاق شهادة' : 'عائد شهادة'),
        c.t('«{0}» {1} — {2}', [paramText(p, 'name'), p['amount'] == null ? '' : _m(c, p, 'amount'), _date(c, a.date.toIso8601String())]),
      );
    case 'installment':
    case 'due':
      final overdue = paramText(p, 'status') == 'overdue';
      final number = p['number'] == null ? '' : ' (${p['number']}${p['count'] == null ? '' : '/${p['count']}'})';
      return (
        c.t(a.kind == 'installment' ? (overdue ? 'قسط متأخر' : 'قسط مستحق') : (overdue ? 'دفعة متأخرة' : 'دفعة مستحقة')),
        c.t('«{0}»{1} {2} — {3}', [paramText(p, 'name'), number, p['amount'] == null ? c.t('بدون مبلغ محدد') : _m(c, p, 'amount'), _date(c, a.date.toIso8601String())]),
      );
  }
  return (a.kind, '');
}

/// A recommendation's title, its explanation and the figures behind it.
(String, String) recommendationText(BuildContext c, Recommendation r) {
  final p = r.params;
  switch (r.kind) {
    case 'shortfall':
      return (c.t('رصيدك قد لا يكفي مدفوعاتك'), c.t('بحسب التوقع ينخفض رصيد المحافظ تحت الصفر يوم {0}. تحتاج {1} على الأقل قبله: أجّل مصروفاً غير ضروري أو حوّل من مدخرات.', [_date(c, p['date']), _m(c, p, 'needed')]));
    case 'over_budget':
      return (c.t('تجاوزت ميزانية «{0}»', [paramText(p, 'category')]), c.t('صرفت {0} من {1} (زيادة {2}). خفّض باقي الشهر أو عدّل الميزانية لتكون واقعية.', [_m(c, p, 'actual'), _m(c, p, 'budget'), _m(c, p, 'over')]));
    case 'reallocate_budget':
      return (c.t('انقل من «{0}» إلى «{1}»', [paramText(p, 'from'), paramText(p, 'to')]), c.t('«{0}» لم يُستخدم منه {1}، ويغطي زيادة «{2}» ({3}) دون رفع إجمالي ميزانيتك.', [paramText(p, 'from'), _m(c, p, 'fromUnused'), paramText(p, 'to'), _m(c, p, 'amount')]));
    case 'reduce_category':
      return (c.t('«{0}» أعلى من معتادك', [paramText(p, 'category')]), c.t('في {0} صرفت {1} مقابل متوسط {2} (+{3}%). العودة للمتوسط توفر الفرق كل شهر.', [paramText(p, 'month'), _m(c, p, 'current'), _m(c, p, 'average'), paramText(p, 'percent')]));
    case 'budget_top_category':
      return (c.t('ضع ميزانية لـ «{0}»', [paramText(p, 'category')]), c.t('أكبر تصنيف إنفاق ({0}% من مصروفاتك) بدون ميزانية. متوسطه {1} — بداية مناسبة.', [paramText(p, 'share'), _m(c, p, 'suggested')]));
    case 'emergency_fund':
      return (c.t('ابنِ احتياطي طوارئ'), c.t('سيولتك {0} تغطي {1} شهر من مصروفاتك. المستهدف 3 شهور ({2}): ادخار {3} شهرياً يسد الفرق ({4}) خلال سنة.', [_m(c, p, 'liquidity'), paramText(p, 'months'), _m(c, p, 'target'), _m(c, p, 'monthlySaving'), _m(c, p, 'gap')]));
    case 'savings_rate':
      return (c.t('ارفع معدل الادخار'), c.t('معدل ادخارك {0}% (دخل {1}، مصروفات {2} شهرياً). الوصول إلى 10% يحتاج توفير {3} شهرياً.', [paramText(p, 'rate'), _m(c, p, 'monthlyIncome'), _m(c, p, 'monthlyExpenses'), _m(c, p, 'needed')]));
    case 'obligations_high':
      return (c.t('التزاماتك مرتفعة'), c.t('مدفوعاتك المجدولة خلال 30 يوماً تساوي {0}% من دخلك الشهري. تجنب التزامات جديدة حتى تنخفض.', [paramText(p, 'share')]));
    case 'idle_cash':
      return (c.t('سيولة أكبر من احتياجك القريب'), c.t('سيولتك تغطي {0} شهر من مصروفاتك. راجع أهدافك قبل أي قرار؛ هذا ليس توصية استثمارية.', [paramText(p, 'months')]));
    case 'make_recurring':
      return (c.t('سجّل «{0}» كمعاملة متكررة', [paramText(p, 'name')]), c.t('تكرر {0} مرات ({1}) بمبلغ {2}. تحويلها لمعاملة متكررة يُدخلها في التوقعات والتذكيرات — لن تُسجل إلا بعد موافقتك.', [paramText(p, 'occurrences'), c.t(frequencyLabels[paramText(p, 'frequency')] ?? ''), _m(c, p, 'amount')]));
  }
  return (r.kind, '');
}

/// A forecast assumption.
String assumptionText(BuildContext c, Params a, String currency) {
  switch (a['code']) {
    case 'variable_spending':
      return c.t('الإنفاق غير المجدول: {0} يومياً (متوسط آخر {1} يوماً، بدون ما سجّلته الجداول).', [_m(c, a, 'daily'), paramText(a, 'days')]);
    case 'unscheduled_income_excluded':
      return c.t('الدخل غير المجدول (غير المرتب والمعاملات المتكررة والعوائد) غير محسوب.');
    case 'no_salary_schedule':
      return c.t('لا يوجد جدول مرتب: المرتب غير متوقع إلا إن كان معاملة متكررة.');
    case 'overdue_counted_today':
      return c.t('{0} مدفوعات متأخرة محسوبة اليوم ({1}).', [paramText(a, 'count'), _m(c, a, 'amount')]);
    case 'unknown_amounts':
      return c.t('{0} موعد بدون مبلغ معروف غير محسوب.', [paramText(a, 'count')]);
    case 'other_currency':
      return c.t('{0} موعد بعملة غير {1} غير محسوب.', [paramText(a, 'count'), currency]);
    case 'cards_excluded':
      return c.t('البطاقات الائتمانية ليست سيولة: مستحقاتها محسوبة مدفوعات في مواعيدها.');
    case 'short_history':
      return c.t('السجل قصير ({0} يوماً): الإنفاق المتوقع أقل دقة.', [paramText(a, 'days')]);
  }
  return '';
}

const forecastSourceLabels = {
  'recurring_income': 'دخل متكرر',
  'recurring_expense': 'مصروف متكرر',
  'salary': 'المرتب',
  'debt_installment': 'قسط قرض',
  'card_payment': 'سداد بطاقة',
  'association_payment': 'قسط جمعية',
  'association_collection': 'قبض جمعية',
  'certificate_return': 'عائد شهادة',
  'certificate_maturity': 'استحقاق شهادة',
  'debt_due': 'دين مستحق',
  'loan_due': 'سلفة مستحقة لك',
  'freelance_payment': 'فريلانس',
  'salary_deduction': 'خصم من المرتب',
  'asset_payment': 'قسط أو صيانة أصل',
};

const healthFactorLabels = {
  'income_vs_expenses': 'الدخل مقابل المصروفات',
  'savings_rate': 'معدل الادخار',
  'obligations': 'الالتزامات',
  'liquidity': 'السيولة',
  'debts': 'الديون',
  'stability': 'الاستقرار المالي',
};

const healthFactorRules = {
  'income_vs_expenses': 'الدخل ÷ المصروفات لآخر 3 شهور مكتملة: 0.90 أو أقل = 0، و1.25 أو أكثر = 100.',
  'savings_rate': '(الدخل − المصروفات) ÷ الدخل: صفر أو أقل = 0، و20% أو أكثر = 100.',
  'obligations': 'المدفوعات المجدولة خلال 30 يوماً ÷ متوسط الدخل الشهري: 60% أو أكثر = 0، و30% أو أقل = 100.',
  'liquidity': 'السيولة المتاحة ÷ متوسط المصروفات الشهرية: صفر = 0، و6 شهور أو أكثر = 100.',
  'debts': 'إجمالي الالتزامات ÷ إجمالي الأصول: 80% أو أكثر = 0، و20% أو أقل = 100.',
  'stability': 'تذبذب الدخل خلال 6 شهور (معامل الاختلاف): 0.6 أو أكثر = 0، و0.1 أو أقل = 100، ثم −10 لكل شهر زادت فيه المصروفات على الدخل.',
};

const healthMissingLabels = {'no_income': 'لا يوجد دخل مسجل', 'no_expenses': 'لا توجد مصروفات مسجلة', 'no_assets': 'لا توجد أصول', 'short_history': 'السجل أقصر من المطلوب'};

const healthGradeLabels = {'excellent': 'ممتازة', 'good': 'جيدة', 'fair': 'متوسطة', 'weak': 'ضعيفة'};

/// The measured value of a factor, worded.
String healthValueText(BuildContext c, HealthFactor f) {
  final v = f.value;
  if (v == null) return '—';
  return switch (f.key) {
    'liquidity' => c.t('{0} شهر', [v]),
    'stability' => v,
    _ => '${(Money.parse(v).value * Money.parse('100').value).round(scale: 1)}%',
  };
}
