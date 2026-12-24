import '../../core/api/api_client.dart';
import '../../core/api/json.dart';

/// The in-app notification centre (`/api/notifications`). Titles and messages
/// are written by the server in Arabic; `actionUrl` is a web path the app maps
/// to its own screens.
class AppNotification {
  const AppNotification({required this.id, required this.category, required this.type, required this.title, required this.message, required this.actionUrl, required this.createdAt, required this.readAt});

  factory AppNotification.fromJson(Json j) => AppNotification(
        id: j['id'] as int,
        category: j['category'] as String,
        type: j['type'] as String,
        title: j['title'] as String,
        message: j['message'] as String,
        actionUrl: j.str('actionUrl'),
        createdAt: j.time('createdAt'),
        readAt: j.timeOrNull('readAt'),
      );

  final int id;

  /// security · certificates · financial · system · progress
  final String category;
  final String type;
  final String title;
  final String message;
  final String? actionUrl;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification read(DateTime at) => AppNotification(id: id, category: category, type: type, title: title, message: message, actionUrl: actionUrl, createdAt: createdAt, readAt: readAt ?? at);
}

class NotificationPage {
  const NotificationPage({required this.items, required this.nextCursor, required this.unreadCount});

  final List<AppNotification> items;

  /// Pass as `before` for the next page; null at the end.
  final int? nextCursor;
  final int unreadCount;
}

/// What the account wants to be told (`/api/notifications/preferences`).
class NotificationPreferences {
  const NotificationPreferences(this.values, {this.emailAvailable = true, this.pushAvailable = false});

  factory NotificationPreferences.fromJson(Json j) {
    final channels = j['channels'] as Json? ?? const {};
    return NotificationPreferences(
      {for (final k in keys) k: j[k] as bool? ?? false},
      emailAvailable: channels['email'] as bool? ?? true,
      pushAvailable: channels['push'] as bool? ?? false,
    );
  }

  /// The schema's fields (notificationPreferencesSchema), in display order.
  static const keys = ['inAppFinancial', 'inAppCertificates', 'inAppBudget', 'inAppExpenseReminder', 'inAppProgress', 'inAppGeneral', 'emailSecurity', 'emailCertificates', 'emailSummaries', 'pushEnabled'];

  final Map<String, bool> values;

  /// Email is configured on the server.
  final bool emailAvailable;

  /// Web Push (browsers) — not this app's channel; native push needs server work (see the report).
  final bool pushAvailable;

  NotificationPreferences copyWith(String key, bool value) => NotificationPreferences({...values, key: value}, emailAvailable: emailAvailable, pushAvailable: pushAvailable);
}

abstract interface class NotificationsRepository {
  /// Newest first; [before] is the previous page's cursor.
  Future<NotificationPage> list({String status = 'all', String? category, int? before, int limit = 20});

  Future<int> unreadCount();

  Future<void> markRead(int id);

  Future<void> markAllRead();

  Future<void> delete(int id);

  Future<NotificationPreferences> preferences();

  Future<NotificationPreferences> savePreferences(NotificationPreferences prefs);
}

class ApiNotificationsRepository implements NotificationsRepository {
  ApiNotificationsRepository(this._api);

  final ApiClient _api;

  @override
  Future<NotificationPage> list({String status = 'all', String? category, int? before, int limit = 20}) async {
    final j = await _api.get('/notifications', query: {'status': status, 'category': category, 'before': before, 'limit': limit}) as Json;
    return NotificationPage(items: [for (final n in j.list('items')) AppNotification.fromJson(n)], nextCursor: j['nextCursor'] as int?, unreadCount: j['unreadCount'] as int? ?? 0);
  }

  @override
  Future<int> unreadCount() async => (await _api.get('/notifications/summary') as Json)['unreadCount'] as int? ?? 0;

  @override
  Future<void> markRead(int id) => _api.post('/notifications/$id/read');

  @override
  Future<void> markAllRead() => _api.post('/notifications/read-all');

  @override
  Future<void> delete(int id) => _api.delete('/notifications/$id');

  @override
  Future<NotificationPreferences> preferences() async => NotificationPreferences.fromJson(await _api.get('/notifications/preferences') as Json);

  @override
  Future<NotificationPreferences> savePreferences(NotificationPreferences prefs) async {
    final saved = await _api.put('/notifications/preferences', prefs.values) as Json;
    return NotificationPreferences.fromJson(saved);
  }
}

/// DEMO: a few invented notifications, kept in memory.
class DemoNotificationsRepository implements NotificationsRepository {
  final _items = <AppNotification>[
    AppNotification(id: 3, category: 'financial', type: 'budget_near', title: 'اقتربت من حد ميزانية «مطاعم»', message: 'صرفت 85% من ميزانية الشهر لهذا التصنيف.', actionUrl: '/budget', createdAt: DateTime.now().subtract(const Duration(hours: 3)), readAt: null),
    AppNotification(id: 2, category: 'progress', type: 'challenge_new', title: '🎯 تحديات أسبوع جديد', message: 'تحدي هذا الأسبوع: «راجع تقاريرك» — 40 نقطة خبرة.', actionUrl: '/progress', createdAt: DateTime.now().subtract(const Duration(days: 1)), readAt: null),
    AppNotification(id: 1, category: 'system', type: 'welcome', title: 'أهلاً بك في مالي', message: 'مساحتك المالية الخاصة جاهزة.', actionUrl: null, createdAt: DateTime.now().subtract(const Duration(days: 4)), readAt: DateTime.now()),
  ];
  var _prefs = NotificationPreferences({for (final k in NotificationPreferences.keys) k: k != 'pushEnabled' && k != 'emailSummaries'});

  Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 350));

  @override
  Future<NotificationPage> list({String status = 'all', String? category, int? before, int limit = 20}) async {
    await _wait();
    final items = _items.where((n) => (status == 'all' || (status == 'unread') != n.isRead) && (category == null || n.category == category)).toList();
    return NotificationPage(items: items, nextCursor: null, unreadCount: _items.where((n) => !n.isRead).length);
  }

  @override
  Future<int> unreadCount() async => _items.where((n) => !n.isRead).length;

  @override
  Future<void> markRead(int id) async {
    final i = _items.indexWhere((n) => n.id == id);
    if (i >= 0) _items[i] = _items[i].read(DateTime.now());
  }

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].read(DateTime.now());
    }
  }

  @override
  Future<void> delete(int id) async => _items.removeWhere((n) => n.id == id);

  @override
  Future<NotificationPreferences> preferences() async {
    await _wait();
    return _prefs;
  }

  @override
  Future<NotificationPreferences> savePreferences(NotificationPreferences prefs) async {
    await _wait();
    return _prefs = prefs;
  }
}
