import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../server_repo.dart';
import '../transactions/transaction_writes.dart' show Transfer;

// ---------------------------------------------------------------- transfers

/// One page of transfers (GET /transfers): the movements between your own
/// wallets — never income or an expense, so they change no total, only where
/// the money is.
class TransfersPage {
  const TransfersPage({required this.items, required this.total, required this.totals, required this.page, required this.pageSize});
  factory TransfersPage.fromJson(Json j) => TransfersPage(
        items: [for (final t in j.list('items')) Transfer.fromJson(t)],
        total: j.intOr('total'),
        totals: [for (final t in j.list('totals')) (currency: t.text('currency', 'EGP'), amount: t.money('amount'), count: t.intOr('count'))],
        page: j.intOr('page', 1),
        pageSize: j.intOr('pageSize', 20),
      );
  final List<Transfer> items;
  final int total;
  final List<({String currency, Money amount, int count})> totals;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;
}

class TransfersRepository extends ServerRepo {
  const TransfersRepository(super.api);

  /// [instrumentId]: transfers made with this payment instrument on either side.
  Future<TransfersPage> list({int? year, int? month, int? walletId, int? instrumentId, String? search, int page = 1, int pageSize = 30}) async =>
      TransfersPage.fromJson(await fetchObj('/transfers', query: {'year': year, 'month': month, 'walletId': walletId, 'instrumentId': instrumentId, 'search': search, 'page': page, 'pageSize': pageSize}));
}

// ---------------------------------------------------------------- activity, what's new

const activitySubjectLabels = {
  'income': 'دخل',
  'expense': 'مصروف',
  'transfer': 'تحويل',
  'wallet': 'محفظة',
  'certificate': 'شهادة',
  'association': 'جمعية',
  'loan': 'سلفة',
  'debt': 'دين',
  'gold': 'ذهب أو فضة',
  'card': 'بطاقة ائتمان',
  'installment': 'خطة تقسيط',
  'budget': 'ميزانية',
  'recurring': 'معاملة متكررة',
  'asset': 'أصل مملوك',
  'portfolio': 'محفظة استثمارية',
  'account': 'الحساب',
};
const activityActionLabels = {'created': 'الإضافات', 'updated': 'التعديلات', 'deleted': 'المحذوفات', 'security': 'أمان الحساب'};
const activityEntryTexts = {'created': 'تمت إضافة {0}', 'updated': 'تم تعديل {0}', 'deleted': 'تم حذف {0}'};
const activityEventLabels = {
  'registered': 'إنشاء الحساب',
  'login_succeeded': 'تسجيل دخول',
  'password_changed': 'تغيير كلمة المرور',
  'password_reset_completed': 'إعادة تعيين كلمة المرور',
  'email_verified': 'تأكيد البريد الإلكتروني',
  'session_revoked': 'إنهاء جلسة على جهاز',
  'other_sessions_revoked': 'تسجيل الخروج من الأجهزة الأخرى',
};

class ActivityEntry {
  const ActivityEntry({required this.key, required this.at, required this.action, required this.subject, required this.recordId, required this.label, required this.amount, required this.currency, required this.event, required this.device, required this.url});
  factory ActivityEntry.fromJson(Json j) => ActivityEntry(
        key: j.text('key'),
        at: j.time('at'),
        action: j.text('action'),
        subject: j.text('subject'),
        recordId: j.intOrNull('recordId'),
        label: j.str('label'),
        amount: j.moneyOrNull('amount'),
        currency: j.str('currency'),
        event: j.str('event'),
        device: j.str('device'),
        url: j.str('url'),
      );
  final String key;
  final DateTime at;
  final String action;
  final String subject;
  final int? recordId;
  final String? label;
  final Money? amount;
  final String? currency;
  final String? event;
  final String? device;
  final String? url;
}

const updateCategoryLabels = {'feature': 'ميزة جديدة', 'improvement': 'تحسين', 'fix': 'إصلاح', 'security': 'أمان', 'financial': 'مالي'};

class AppUpdate {
  const AppUpdate({required this.id, required this.category, required this.version, required this.publishedAt, required this.editedAt, required this.unread, required this.texts});
  factory AppUpdate.fromJson(Json j) => AppUpdate(
        id: j.intOr('id'),
        category: j.text('category'),
        version: j.str('version'),
        publishedAt: j.time('publishedAt'),
        editedAt: j.timeOrNull('editedAt'),
        unread: j.flag('unread'),
        texts: (title: j.text('title'), body: j.text('body'), titleAr: j.str('titleAr'), bodyAr: j.str('bodyAr'), titleEn: j.str('titleEn'), bodyEn: j.str('bodyEn')),
      );
  final int id;
  final String category;
  final String? version;
  final DateTime publishedAt;
  final DateTime? editedAt;
  final bool unread;
  final ({String title, String body, String? titleAr, String? bodyAr, String? titleEn, String? bodyEn}) texts;

  /// The title and description in [english] or Arabic: that language's text, else the other's, else the original (shared localizeUpdate).
  ({String title, String body}) localized(bool english) {
    final t = texts;
    final ar = t.titleAr != null && t.bodyAr != null ? (title: t.titleAr!, body: t.bodyAr!) : null;
    final en = t.titleEn != null && t.bodyEn != null ? (title: t.titleEn!, body: t.bodyEn!) : null;
    return (english ? (en ?? ar) : (ar ?? en)) ?? (title: t.title, body: t.body);
  }
}

class WorkspaceRepository extends ServerRepo {
  const WorkspaceRepository(super.api);

  /// A page of the activity log, newest first; [cursor] is the previous page's `next`.
  Future<({List<ActivityEntry> entries, String? next})> activity({String? subject, String? action, String? cursor}) async {
    final j = await fetchObj('/activity', query: {'subject': subject, 'action': action, 'cursor': cursor});
    return (entries: [for (final e in j.list('entries')) ActivityEntry.fromJson(e)], next: j.str('next'));
  }

  Future<({List<AppUpdate> updates, int unread})> updates() async {
    final j = await fetchObj('/updates');
    return (updates: [for (final u in j.list('updates')) AppUpdate.fromJson(u)], unread: j.intOr('unreadCount'));
  }

  Future<void> markUpdatesSeen() => post('/updates/seen');

  Future<int> unreadUpdates() async => (await fetchObj('/updates/unread')).intOr('count');
}

// ---------------------------------------------------------------- wallets: trend and order

/// A wallet's end-of-day balance over the last 30 days (GET /wallets/trends):
/// coverage full / partial (opened during the period: no percentage) / unavailable.
class WalletTrend {
  const WalletTrend(this.j);
  final Json j;

  int get walletId => j.intOr('walletId');
  String get coverage => j.text('coverage', 'unavailable');
  List<({String date, Money balance})> get points => [for (final p in j.list('points')) (date: p.text('date'), balance: Money.parse(p.text('balance', '0')))];
  String? get direction => j.str('direction');
  String? get percent => j.str('percent');
  int get days => j.intOr('days', 30);
}

/// The wallets' 30-day trends and the account's saved order (web features/wallets: MiniTrend, order).
class WalletExtrasRepository extends ServerRepo {
  const WalletExtrasRepository(super.api);

  Future<Map<int, WalletTrend>> trends() async => {for (final t in await fetchList('/wallets/trends')) t.intOr('walletId'): WalletTrend(t)};

  /// {mode: custom | name | balance_desc | balance_asc, ids: the custom order}.
  Future<Json> order() => fetchObj('/wallets/order');
  Future<void> saveOrder(String mode, [List<int>? ids]) => put('/wallets/order', {'mode': mode, 'ids': ?ids});
}
