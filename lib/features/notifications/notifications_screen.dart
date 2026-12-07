import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mally_notify/mally_notify.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/api/api_client.dart' show ApiException;
import '../../core/i18n/strings.dart';
import '../../core/push/app_push.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/palette.dart';
import '../../data/notifications/notifications_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';
import '../onboarding/onboarding_screen.dart' show NotificationPreferenceList;

/// The notification centre (web NotificationsPage): newest first, all or
/// unread only; opening one marks it read and goes where it points; a swipe
/// deletes; «قراءة الكل»; page after page as the end comes near. Settings
/// are one tap away.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.onChanged});

  /// The unread count may have changed (the bell's badge refreshes).
  final VoidCallback? onChanged;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _status = 'all';
  final _items = <AppNotification>[];
  int? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _unread = 0;
  int _request = 0;

  NotificationsRepository get _repo => Repos.of(context).notifications;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _repo.list(status: _status);
      if (!mounted || request != _request) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _cursor = page.nextCursor;
        _unread = page.unreadCount;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل الإشعارات';
      });
    }
  }

  Future<void> _more() async {
    if (_loadingMore || _cursor == null) return;
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final page = await _repo.list(status: _status, before: _cursor);
      if (!mounted || request != _request) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.isRead) {
      setState(() {
        final i = _items.indexWhere((x) => x.id == n.id);
        if (i >= 0) _items[i] = n.read(DateTime.now());
        _unread = (_unread - 1).clamp(0, 1 << 30);
      });
      try {
        await _repo.markRead(n.id);
      } catch (_) {}
      widget.onChanged?.call();
    }
    if (n.actionUrl != null && mounted) {
      final shell = ShellNavigation.maybeOf(context);
      Navigator.of(context).pop();
      if (shell != null && context.mounted) await openLink(context, n.actionUrl!);
    }
  }

  Future<void> _readAll() async {
    try {
      await _repo.markAllRead();
      widget.onChanged?.call();
      if (!mounted) return;
      showDone(context, context.t('تم تعليم كل الإشعارات كمقروءة'));
      _load();
    } catch (_) {
      if (mounted) showProblem(context, context.t('حدث خطأ غير متوقع'));
    }
  }

  Future<void> _delete(AppNotification n) async {
    setState(() => _items.removeWhere((x) => x.id == n.id));
    try {
      await _repo.delete(n.id);
      widget.onChanged?.call();
    } catch (_) {
      if (mounted) {
        showProblem(context, context.t('تعذر الحذف'));
        _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: AmbientBackground(
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) _more();
            return false;
          },
          child: RefreshIndicator(
            onRefresh: _load,
            color: p.brandText,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: p.background,
                  surfaceTintColor: Colors.transparent,
                  scrolledUnderElevation: 0,
                  title: Text(
                    context.t('الإشعارات'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong),
                  ),
                  actions: [
                    IconButton(
                      tooltip: context.t('قراءة الكل'),
                      onPressed: _unread == 0 ? null : _readAll,
                      icon: Icon(LucideIcons.checkCheck, size: 21, color: _unread == 0 ? p.textFaint : p.text),
                    ),
                    IconButton(
                      tooltip: context.t('إعدادات الإشعارات'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen())),
                      icon: Icon(LucideIcons.settings2, size: 21, color: p.text),
                    ),
                  ],
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: Segmented<String>(
                      options: [('all', context.t('الكل')), ('unread', _unread > 0 ? '${context.t('غير المقروءة')} ($_unread)' : context.t('غير المقروءة'))],
                      value: _status,
                      onChanged: (v) {
                        if (v == _status) return;
                        setState(() => _status = v);
                        _load();
                      },
                    ),
                  ),
                ),
                SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: _list(context)),
                SliverToBoxAdapter(child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final p = context.palette;
    if (_loading && _items.isEmpty) {
      return const SliverToBoxAdapter(
        child: Shimmer(
          child: Column(children: [SkeletonBox(height: 78, radius: 18), SizedBox(height: 10), SkeletonBox(height: 78, radius: 18), SizedBox(height: 10), SkeletonBox(height: 78, radius: 18)]),
        ),
      );
    }
    if (_error != null && _items.isEmpty) {
      return SliverToBoxAdapter(
        child: GlassSurface(
          child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load),
        ),
      );
    }
    if (_items.isEmpty) {
      return SliverToBoxAdapter(
        child: GlassSurface(
          child: StateMessage(icon: LucideIcons.bellOff, title: context.t(_status == 'unread' ? 'لا توجد إشعارات غير مقروءة' : 'لا توجد إشعارات')),
        ),
      );
    }
    return SliverList.builder(
      itemCount: _items.length + (_cursor != null ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _items.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: p.brandText)),
            ),
          );
        }
        final n = _items[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Dismissible(
            key: ValueKey(n.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: AlignmentDirectional.centerEnd,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(color: p.expenseSoft, borderRadius: BorderRadius.circular(18)),
              child: Icon(LucideIcons.trash2, color: p.expense),
            ),
            onDismissed: (_) => _delete(n),
            child: _NotificationTile(notification: n, onTap: () => _open(n)),
          ),
        );
      },
    );
  }
}

IconData _categoryIcon(String c) => switch (c) {
  'security' => LucideIcons.shieldAlert,
  'certificates' => LucideIcons.scrollText,
  'financial' => LucideIcons.wallet,
  'progress' => LucideIcons.trophy,
  _ => LucideIcons.bell,
};

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  String _ago(BuildContext context, DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return context.t('الآن');
    if (d.inMinutes < 60) return context.t('منذ {0} دقيقة', [d.inMinutes]);
    if (d.inHours < 24) return context.t('منذ {0} ساعة', [d.inHours]);
    return context.longDate(t);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = notification;
    return Semantics(
      label: n.isRead ? null : context.t('غير مقروء'),
      child: Pressable(
        onTap: onTap,
        scale: 0.985,
        child: AnimatedContainer(
          duration: context.motion(Motion.medium),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: n.isRead ? (p.isDark ? const Color(0x08FFFFFF) : Colors.white) : (p.isDark ? const Color(0x1A14A383) : const Color(0xFFF0FAF7)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : p.divider),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(12)),
                child: Icon(_categoryIcon(n.category), size: 18, color: p.brandText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t(n.title),
                      style: TextStyle(fontSize: 14.5, fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800, color: p.textStrong),
                    ),
                    const SizedBox(height: 2),
                    Text(context.t(n.message), style: TextStyle(fontSize: 13, height: 1.5, color: p.textMuted)),
                    const SizedBox(height: 6),
                    Text(_ago(context, n.createdAt), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                  ],
                ),
              ),
              if (!n.isRead)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: p.brandText, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Notification settings (web PreferencesForm), saved to the account.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  NotificationPreferences? _prefs;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final prefs = await Repos.of(context).notifications.preferences();
      if (mounted) setState(() => _prefs = prefs);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر تحميل البيانات');
    }
  }

  /// Every switch saves at once; a refusal puts it back.
  Future<void> _change(NotificationPreferences next) async {
    final before = _prefs;
    setState(() {
      _prefs = next;
      _saving = true;
    });
    try {
      final saved = await Repos.of(context).notifications.savePreferences(next);
      if (mounted) setState(() => _prefs = saved);
    } catch (_) {
      if (mounted) {
        setState(() => _prefs = before);
        showProblem(context, context.t('تعذر حفظ الإعدادات'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          context.t('إعدادات الإشعارات'),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong),
        ),
        actions: [
          if (_saving)
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: p.brandText)),
            ),
        ],
      ),
      body: AmbientBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (_prefs == null && _error == null) const Shimmer(child: SkeletonBox(height: 400, radius: 18)),
            if (_error != null)
              GlassSurface(
                child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load),
              ),
            if (_prefs != null)
              GlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: NotificationPreferenceList(prefs: _prefs!, onChanged: _change),
              ),
            const SizedBox(height: 12),
            const PhonePushCard(),
          ],
        ),
      ),
    );
  }
}

/// Notices outside the app (the phone's notification shade): whether this phone gets them, and a test.
class PhonePushCard extends StatefulWidget {
  const PhonePushCard({super.key});

  @override
  State<PhonePushCard> createState() => _PhonePushCardState();
}

class _PhonePushCardState extends State<PhonePushCard> {
  bool? _phoneAllows;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (AppPush.available) MallyNotify.enabled().then((v) => mounted ? setState(() => _phoneAllows = v) : null, onError: (_) {});
  }

  Future<void> _test() async {
    final api = Repos.of(context).api;
    if (api == null) return;
    setState(() => _sending = true);
    try {
      await AppPush.sendTest(api);
      if (mounted) showDone(context, context.t('تم الإرسال — هيظهر الإشعار على الموبايل خلال ثوانٍ.'));
    } on ApiException catch (e) {
      if (mounted) showProblem(context, '${context.t('تعذر إرسال الإشعار التجريبي')}: ${context.t(e.message)}');
    } catch (_) {
      if (mounted) showProblem(context, context.t('تعذر إرسال الإشعار التجريبي'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted);
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.bellRing, size: 18, color: p.brandText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.t('إشعارات على الموبايل'),
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!AppPush.available)
            Text(context.t('الإشعارات خارج التطبيق غير مفعّلة في هذه النسخة؛ الإشعارات تظهر هنا داخل التطبيق.'), style: text)
          else ...[
            Text(context.t('تنبيهاتك بتظهر في شريط الإشعارات وعلى شاشة القفل حتى والتطبيق مقفول. نص الإشعار لا يمر على أي خدمة خارجية: التطبيق يجيبه من حسابك مباشرة.'), style: text),
            if (_phoneAllows == false) ...[
              const SizedBox(height: 6),
              Text(
                context.t('الموبايل مانع إشعارات مالي — فعّلها من إعدادات الموبايل ← التطبيقات ← مالي ← الإشعارات.'),
                style: TextStyle(fontSize: 12.5, height: 1.6, fontWeight: FontWeight.w700, color: p.expense),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(onPressed: _sending ? null : _test, icon: const Icon(LucideIcons.send, size: 16), label: Text(context.t('إرسال إشعار تجريبي'))),
            ),
          ],
        ],
      ),
    );
  }
}
