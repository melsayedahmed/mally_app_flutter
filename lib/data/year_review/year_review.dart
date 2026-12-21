import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../server_repo.dart';

/// The home banner the administrator writes on the web (/admin/app-banners): a ticket above «أحدث العمليات».
/// `GET /api/app-banner` → the one to show today (or none); a «ملخص السنة» banner also says how far the account is.
class AppBannerData {
  const AppBannerData({
    required this.id,
    required this.version,
    required this.title,
    this.body,
    this.ctaLabel,
    this.sideLabel,
    required this.background,
    required this.foreground,
    required this.accent,
    required this.action,
    this.actionTarget,
    this.lockedBody,
    this.lockedCtaLabel,
    this.review,
  });

  final int id;

  /// Changes whenever the administrator edits it: a closed banner shows again then.
  final String version;
  final String title;
  final String? body;
  final String? ctaLabel;
  final String? sideLabel;
  final Color background;
  final Color foreground;
  final Color accent;

  /// none · year_review · route · url
  final String action;
  final String? actionTarget;
  final String? lockedBody;
  final String? lockedCtaLabel;
  final YearReviewStatus? review;

  bool get locked => review != null && !review!.ready;

  /// The words shown now: a locked year review says how many records are left.
  String? get shownBody => locked ? (lockedBody ?? 'فاضل {0} معاملة ونجهزهولك.').replaceAll('{0}', '${review!.remaining}') : body;
  String? get shownCta => locked ? (lockedCtaLabel ?? 'أضف معاملة') : ctaLabel;

  static Color _color(Object? hex, Color fallback) {
    final s = '$hex'.replaceFirst('#', '');
    final v = int.tryParse(s, radix: 16);
    return s.length == 6 && v != null ? Color(0xFF000000 | v) : fallback;
  }

  factory AppBannerData.fromJson(Json json) {
    final b = json['banner'] as Json;
    final r = json['yearReview'] as Json?;
    String? opt(String k) => (b[k] as String?)?.trim().isNotEmpty == true ? b[k] as String : null;
    return AppBannerData(
      id: (b['id'] as num).toInt(),
      version: '${json['version']}',
      title: '${b['title']}',
      body: opt('body'),
      ctaLabel: opt('ctaLabel'),
      sideLabel: opt('sideLabel'),
      background: _color(b['backgroundColor'], const Color(0xFFDCF05A)),
      foreground: _color(b['textColor'], const Color(0xFF111111)),
      accent: _color(b['accentColor'], const Color(0xFF6B8A00)),
      action: '${b['action']}',
      actionTarget: opt('actionTarget'),
      lockedBody: opt('lockedBody'),
      lockedCtaLabel: opt('lockedCtaLabel'),
      review: r == null
          ? null
          : YearReviewStatus(year: (r['year'] as num).toInt(), transactions: (r['transactions'] as num).toInt(), required: (r['required'] as num).toInt(), ready: r['ready'] == true),
    );
  }
}

class YearReviewStatus {
  const YearReviewStatus({required this.year, required this.transactions, required this.required, required this.ready});

  final int year;
  final int transactions;
  final int required;
  final bool ready;

  int get remaining => (required - transactions).clamp(0, required);
}

class YearCategory {
  const YearCategory({required this.name, required this.color, required this.amount, required this.share, required this.count});

  final String name;
  final Color color;
  final Money amount;
  final double share;
  final int count;
}

class YearMonth {
  const YearMonth(this.month, this.income, this.expenses);

  final int month;
  final Money income;
  final Money expenses;
}

/// «ملخص السنة» (`GET /api/year-review/:year`): the account's own year, in its currency.
class YearReviewData {
  const YearReviewData({
    required this.year,
    required this.currency,
    required this.transactions,
    required this.required,
    required this.ready,
    required this.recordDays,
    required this.activeDays,
    required this.bestStreak,
    required this.income,
    required this.expenses,
    required this.saved,
    required this.savingsRate,
    required this.categories,
    required this.months,
    this.topMonth,
    this.calmMonth,
    this.topDay,
    this.biggest,
    required this.persona,
    this.netWorth,
    this.investing,
    required this.progress,
    required this.uncle,
  });

  final int year;
  final String currency;
  final int transactions;
  final int required;
  final bool ready;
  final int recordDays;
  final int activeDays;
  final int bestStreak;
  final Money income;
  final Money expenses;
  final Money saved;
  final double? savingsRate;
  final List<YearCategory> categories;
  final List<YearMonth> months;
  final YearMonth? topMonth;
  final YearMonth? calmMonth;
  final ({DateTime date, Money amount, int count, String? category})? topDay;
  final ({DateTime date, Money amount, String? description, String category})? biggest;
  final ({String key, String title, String description, String emoji}) persona;
  final ({DateTime from, Money fromValue, DateTime to, Money toValue, Money change, double? percent})? netWorth;
  final ({String gold, String silver, int stockBuys, Money dividends, Money certificateReturns})? investing;
  final ({int xp, int level, String levelTitle, int achievements, int payouts}) progress;
  final String uncle;

  static Money _m(Object? v) => Money.parse('${v ?? '0'}');
  static DateTime _d(Object? v) => DateTime.parse('$v');

  factory YearReviewData.fromJson(Json j) {
    final months = [for (final m in j['months'] as List) m as Json];
    YearMonth month(Json? m) => YearMonth((m!['month'] as num).toInt(), Money.zero, _m(m['expenses']));
    final topDay = j['topDay'] as Json?;
    final biggest = j['biggestExpense'] as Json?;
    final persona = j['persona'] as Json;
    final nw = j['netWorth'] as Json?;
    final inv = j['investing'] as Json?;
    final p = j['progress'] as Json;
    return YearReviewData(
      year: (j['year'] as num).toInt(),
      currency: '${j['currency']}',
      transactions: (j['transactions'] as num).toInt(),
      required: (j['required'] as num).toInt(),
      ready: j['ready'] == true,
      recordDays: (j['recordDays'] as num).toInt(),
      activeDays: (j['activeDays'] as num).toInt(),
      bestStreak: (j['bestStreak'] as num).toInt(),
      income: _m(j['income']),
      expenses: _m(j['expenses']),
      saved: _m(j['saved']),
      savingsRate: (j['savingsRate'] as num?)?.toDouble(),
      categories: [
        for (final c in (j['topCategories'] as List).cast<Json>())
          YearCategory(name: '${c['name']}', color: AppBannerData._color(c['color'], const Color(0xFF64748B)), amount: _m(c['amount']), share: (c['share'] as num).toDouble(), count: (c['count'] as num).toInt()),
      ],
      months: [for (final m in months) YearMonth((m['month'] as num).toInt(), _m(m['income']), _m(m['expenses']))],
      topMonth: j['topMonth'] == null ? null : month(j['topMonth'] as Json),
      calmMonth: j['calmMonth'] == null ? null : month(j['calmMonth'] as Json),
      topDay: topDay == null ? null : (date: _d(topDay['date']), amount: _m(topDay['amount']), count: (topDay['count'] as num).toInt(), category: topDay['category'] as String?),
      biggest: biggest == null ? null : (date: _d(biggest['date']), amount: _m(biggest['amount']), description: biggest['description'] as String?, category: '${biggest['category']}'),
      persona: (key: '${persona['key']}', title: '${persona['title']}', description: '${persona['description']}', emoji: '${persona['emoji']}'),
      netWorth: nw == null
          ? null
          : (
              from: _d((nw['from'] as Json)['date']),
              fromValue: _m((nw['from'] as Json)['value']),
              to: _d((nw['to'] as Json)['date']),
              toValue: _m((nw['to'] as Json)['value']),
              change: _m(nw['change']),
              percent: (nw['changePercent'] as num?)?.toDouble(),
            ),
      investing: inv == null
          ? null
          : (gold: '${inv['goldGrams']}', silver: '${inv['silverGrams']}', stockBuys: (inv['stockBuys'] as num).toInt(), dividends: _m(inv['dividends']), certificateReturns: _m(inv['certificateReturns'])),
      progress: (
        xp: (p['xp'] as num).toInt(),
        level: (p['level'] as num).toInt(),
        levelTitle: '${p['levelTitle']}',
        achievements: (p['achievements'] as num).toInt(),
        payouts: (p['associationPayouts'] as num).toInt(),
      ),
      uncle: '${j['uncle']}',
    );
  }
}

/// The banner and the year's story: the server's, or (the demo build, no server) a sample to review the look.
class YearReviewRepository {
  const YearReviewRepository(this.api);

  final ApiClient? api;

  bool get isDemo => api == null;

  Future<AppBannerData?> currentBanner() async {
    if (api == null) return AppBannerData.fromJson(demoBannerJson);
    final data = await ServerRepo(api).fetch('/app-banner');
    return data == null ? null : AppBannerData.fromJson(data as Json);
  }

  Future<YearReviewData> review(int year) async {
    if (api == null) return YearReviewData.fromJson(demoYearReviewJson(year));
    return YearReviewData.fromJson(await ServerRepo(api).fetchObj('/year-review/$year'));
  }
}

/// DEMO: invented figures, for reviewing the look without a server.
const Json demoBannerJson = {
  'version': 'demo-1',
  'banner': {
    'id': 0,
    'title': 'ملخص عام 2026 في مالي',
    'body': 'سنتك كلها في رحلة قصيرة: صرفت فين، وفرت كام، وإيه شخصيتك المالية.',
    'ctaLabel': 'شوف رحلتك',
    'sideLabel': '2026',
    'backgroundColor': '#dcf05a',
    'textColor': '#111111',
    'accentColor': '#6b8a00',
    'action': 'year_review',
    'lockedBody': 'فاضل {0} معاملة ونجهزهولك.',
    'lockedCtaLabel': 'أضف معاملة',
  },
  'yearReview': {'year': 2026, 'transactions': 214, 'required': 30, 'ready': true},
};

Json demoYearReviewJson(int year) => {
      'year': year,
      'currency': 'EGP',
      'transactions': 214,
      'required': 30,
      'ready': true,
      'recordDays': 163,
      'activeDays': 201,
      'bestStreak': 23,
      'income': '186000.00',
      'expenses': '131420.50',
      'saved': '54579.50',
      'savingsRate': 29.3,
      'topCategories': [
        {'name': 'أكل', 'color': '#f97316', 'icon': null, 'amount': '38250.00', 'share': 29.1, 'count': 71},
        {'name': 'مواصلات', 'color': '#0ea5e9', 'icon': null, 'amount': '21400.00', 'share': 16.3, 'count': 48},
        {'name': 'فواتير', 'color': '#a855f7', 'icon': null, 'amount': '17900.00', 'share': 13.6, 'count': 24},
      ],
      'months': [
        for (var m = 1; m <= 12; m++) {'month': m, 'income': '15500.00', 'expenses': '${[9800, 10400, 12950, 9100, 11800, 8700, 13900, 10200, 9900, 11300, 10070, 13300][m - 1]}.00'},
      ],
      'topMonth': {'month': 7, 'expenses': '13900.00'},
      'calmMonth': {'month': 6, 'expenses': '8700.00'},
      'topDay': {'date': '$year-07-14', 'amount': '4350.00', 'count': 3, 'category': 'هدايا'},
      'biggestExpense': {'date': '$year-07-14', 'amount': '3800.00', 'description': 'هدية عيد ميلاد', 'category': 'هدايا'},
      'persona': {'key': 'balanced', 'title': 'المتوازن', 'description': 'بتصرف بعقل وبتوفّر بهدوء. ماشي صح.', 'emoji': '⚖️'},
      'netWorth': {
        'from': {'date': '$year-01-01', 'value': '240000.00'},
        'to': {'date': '$year-12-20', 'value': '296500.00'},
        'change': '56500.00',
        'changePercent': 23.5,
      },
      'investing': {'goldGrams': '12.500', 'silverGrams': '0.000', 'stockBuys': 9, 'dividends': '1240.00', 'certificateReturns': '8600.00'},
      'progress': {'xp': 4820, 'level': 12, 'levelTitle': 'مخطط', 'achievements': 14, 'associationPayouts': 1},
      'uncle': 'مش وحش خالص. لو زوّدت التوفير شوية صغيرين، ${year + 1} هتفرق معاك.',
    };
