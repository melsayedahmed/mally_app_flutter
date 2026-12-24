import 'package:material_ui/material_ui.dart';

import '../core/i18n/strings.dart';
import '../core/push/app_push.dart';
import 'dart:async';

import 'package:mally_widgets/mally_widgets.dart';

import '../core/security/app_lock.dart';
import '../core/settings/app_settings.dart';
import '../core/widgets/home_widgets.dart';

import 'package:mally_notify/mally_notify.dart';

import '../core/period/period.dart';
import '../data/auth/auth_repository.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/transactions/transactions_screen.dart';
import '../ui/shell/bottom_nav.dart';
import '../features/quick_add/quick_add_sheet.dart';
import '../features/transactions/tx_form_screen.dart';
import '../features/more/more_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/search/search_screen.dart';
import '../features/smart/ai_screen.dart';
import '../features/wallets/wallets_screen.dart';
import '../data/transactions/transaction_models.dart';
import 'navigation.dart';
import 'repositories.dart';
import '../ui/widgets/feedback.dart';
import '../ui/widgets/member_photo.dart';
import '../data/sms/bank_sms_service.dart';
import '../data/sms/sms_templates.dart';
import '../features/sms/bank_sms_screen.dart';
import 'mally_app.dart';

/// The signed-in app: the bottom bar, the centre «+», and the four tabs (home, wallets, «عم فلوس», more)
/// behind them. A tab is built the first time it is opened and then kept —
/// switching back is instant, its scroll position and filters still there.
/// Only the shown tab ticks (animations) and takes touches. The month is one
/// [SelectedPeriod] for every tab, as on the web.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.session});

  final AuthSession? session;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final _period = SelectedPeriod();
  final _unread = ValueNotifier<int>(0);
  MobileTab _tab = MobileTab.home;
  final _opened = <MobileTab>{MobileTab.home};
  late final AppRepositories _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ShellNavigation.overTabs = _overTabs;
    MemberPhoto.forgetAll(); // a new session: no photo of a previous account stays in memory
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshUnread();
      _repos.changes.addListener(_refreshUnread);
      final api = _repos.api;
      if (api != null) AppPush.start(api, onNew: _refreshUnread, open: _openNotice, account: widget.session?.userId ?? 0);
      // Home-screen widgets: kept up to date while signed in; their taps open the expense form or the notifications.
      if (api != null) {
        _repos.changes.addListener(_scheduleWidgets);
        AppLock.instance.enabled.addListener(_widgetsHidden);
        _amountsHidden = SettingsScope.of(context).amountsHidden..addListener(_widgetsHidden);
        _widgetsHidden();
        _syncWidgets();
        _widgetTaps = MallyWidgets.actions.listen(_onWidget);
        MallyWidgets.launchAction().then((a) {
          if (a != null) _onWidget(a);
        });
      }
      // Bank messages (direct-download Android build, when the user turned it on): a look each time the app opens,
      // with the bank formats the administrator taught.
      if (api != null) {
        BankSms.instance.templatesSource = () async => [for (final j in (await api.get('/sms-templates') as List).cast<Map<String, dynamic>>()) SmsTemplateRule.fromJson(j)];
        BankSms.instance.noticeWords = {
          'title': context.t('عملية من رسائل البنك'),
          'body': context.t('{0} — {1}. افتح مالي وأكّدها.'),
          'channel': context.t('رسائل البنك'),
          'channelDescription': context.t('عملية لقيناها في رسالة بنك أو محفظة، مستنية تأكيدك.'),
        };
        _bankSmsLook();
      }
    });
  }

  /// Back in the foreground: a phone whose registration for notifications failed tries again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final api = _repos.api;
    if (state == AppLifecycleState.resumed && api != null) {
      AppPush.retryIfNeeded(api);
      _bankSmsLook();
      _syncWidgets();
    }
  }

  StreamSubscription<String>? _widgetTaps;
  Timer? _widgetsTimer;
  ValueNotifier<bool>? _amountsHidden;

  /// Amounts hidden on the home screen while the app lock or «إخفاء المبالغ» is on.
  void _widgetsHidden() => MallyWidgets.setHidden(AppLock.instance.enabled.value || (_amountsHidden?.value ?? false));

  /// After a save: once things settle (a few saves in a row update once).
  void _scheduleWidgets() {
    _widgetsTimer?.cancel();
    _widgetsTimer = Timer(const Duration(seconds: 2), _syncWidgets);
  }

  /// This month's «فاضل كام» and «عم فلوس»'s last comment — only when a widget is on the home screen.
  Future<void> _syncWidgets() async {
    final api = _repos.api;
    if (api == null || await MallyWidgets.placed() == 0 || !mounted) return;
    final now = DateTime.now();
    final english = context.isEnglish;
    try {
      final d = await _repos.dashboard.fetchOverview(year: now.year, month: now.month);
      if (mounted) await HomeWidgetsSync.spend(context, d);
    } catch (_) {}
    try {
      await HomeWidgetsSync.uncleFromApi(api, english: english);
    } catch (_) {}
  }

  /// A widget was tapped: the expense form (on a category), the notifications, or just the app.
  Future<void> _onWidget(String action) async {
    final context = _inner ?? this.context;
    if (!context.mounted) return;
    final uri = Uri.parse('w://$action');
    if (uri.host == 'expense') {
      Navigator.of(context).popUntil((r) => r.isFirst);
      final message = await openTxForm(context, kind: FormKind.expense, categoryId: int.tryParse(uri.queryParameters['category'] ?? ''));
      if (message != null && context.mounted) showDone(context, context.t(message));
    } else if (uri.host == 'notifications') {
      Navigator.of(context).popUntil((r) => r.isFirst);
      _openNotifications();
    }
  }

  bool _smsPrompting = false;
  DateTime? _smsLaterUntil;
  int _smsLaterCount = 0;

  /// Each time the app opens or comes back: the bank messages read, then the suggestions to confirm one by one
  /// (put off: asked again in half an hour, or sooner when a new one comes) — or, while the reading is off, every
  /// few days whether to turn it on.
  Future<void> _bankSmsLook() async {
    final sms = BankSms.instance;
    await sms.scan().catchError((_) {});
    final context = _inner;
    if (_smsPrompting || !mounted || context == null || !context.mounted) return;
    _smsPrompting = true;
    try {
      final waiting = sms.pending.value.length;
      if (waiting > 0) {
        final until = _smsLaterUntil;
        if (until != null && DateTime.now().isBefore(until) && waiting <= _smsLaterCount) return;
        if (await confirmBankSmsOnOpen(context)) {
          _smsLaterUntil = DateTime.now().add(const Duration(minutes: 30));
          _smsLaterCount = sms.pending.value.length;
        }
      } else if (await sms.shouldAsk() && context.mounted) {
        await askToTurnOnBankSms(context);
      }
    } finally {
      _smsPrompting = false;
    }
  }

  /// A context inside [ShellNavigation] (links open from there).
  BuildContext? _inner;

  /// A notice tapped in the phone's shade: marked read, then its page (or the notifications).
  Future<void> _openNotice(OpenedNotice notice) async {
    final context = _inner;
    if (context == null || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    try {
      await _repos.notifications.markRead(notice.id);
    } catch (_) {}
    _refreshUnread();
    if (!context.mounted) return;
    final url = notice.url;
    if (url == null || url.isEmpty) {
      _openNotifications();
    } else {
      await openLink(context, url);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (identical(ShellNavigation.overTabs, _overTabs)) ShellNavigation.overTabs = null;
    _repos.changes.removeListener(_refreshUnread);
    _repos.changes.removeListener(_scheduleWidgets);
    AppLock.instance.enabled.removeListener(_widgetsHidden);
    _amountsHidden?.removeListener(_widgetsHidden);
    _widgetTaps?.cancel();
    _widgetsTimer?.cancel();
    _period.dispose();
    _unread.dispose();
    super.dispose();
  }

  /// The bell's badge: the server's unread count (a failure keeps the last one).
  Future<void> _refreshUnread() async {
    try {
      final count = await _repos.notifications.unreadCount();
      if (mounted) _unread.value = count;
    } catch (_) {}
  }

  Future<void> _addFrom(FormKind kind) async {
    final message = await openTxForm(context, kind: kind);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  void _select(MobileTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _opened.add(tab);
    });
  }

  /// A tab chosen from a page over the tabs: the pages close, then the tab.
  void _show(MobileTab tab) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    _select(tab);
  }

  /// The shell's ways around a page over the tabs ([ShellNavigation.overTabs] for the pages that don't have them).
  ShellNavigation _ways(Widget page, {VoidCallback? notifications, VoidCallback? search}) => ShellNavigation(
    select: _show,
    period: _period,
    unread: _unread,
    openTransactions: _openTransactions,
    openNotifications: notifications ?? _openNotifications,
    openSearch: search ?? _openSearch,
    child: page,
  );

  late final ShellNavigation _overTabs = _ways(const SizedBox.shrink());

  /// «العمليات» while it is open: a link to it goes back to it instead of opening it twice.
  Route<void>? _transactions;

  /// «العمليات» over the tabs (from «المزيد», the dashboard, a link), on the app's month, with the «+» it had as a tab.
  void _openTransactions() {
    final open = _transactions;
    if (open != null && open.isActive) return Navigator.of(context).popUntil((r) => identical(r, open));
    Navigator.of(context).push(
      _transactions = MaterialPageRoute<void>(
        builder: (_) => _ways(
          Builder(
            builder: (page) => Scaffold(
              floatingActionButton: MediaQuery.viewInsetsOf(page).bottom > 0 ? null : MallyAddButton(onTap: () => showQuickAdd(page, more: quickAddExtras)),
              floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
              body: TransactionsScreen(
                repository: _repos.transactions,
                period: _period,
                changes: _repos.changes,
                onAdd: () => _addFrom(FormKind.expense),
                onOpenMovement: (m) => openMovement(page, m),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ways(NotificationsScreen(onChanged: _refreshUnread), notifications: () {})));
    _refreshUnread();
  }

  void _openSearch() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ways(const SearchScreen(), search: () {})));

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final repos = _repos;
    return ShellNavigation(
      select: _select,
      period: _period,
      unread: _unread,
      openTransactions: _openTransactions,
      openNotifications: _openNotifications,
      openSearch: _openSearch,
      child: Builder(
        builder: (inner) {
          _inner = inner;
          return PopScope(
            // Back on another tab goes home first.
            canPop: _tab == MobileTab.home,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _select(MobileTab.home);
            },
            child: Scaffold(
              extendBody: true,
              // The «+» steps aside while the keyboard is up (searching).
              floatingActionButton: keyboard ? null : MallyAddButton(onTap: () => showQuickAdd(context, more: quickAddExtras)),
              floatingActionButtonLocation: const AddButtonLocation(),
              bottomNavigationBar: MallyBottomNav(current: _tab, onTab: _select),
              body: Stack(
                fit: StackFit.expand,
                children: [
                  if (_opened.contains(MobileTab.home))
                    _TabLayer(
                      key: const ValueKey(MobileTab.home),
                      active: _tab == MobileTab.home,
                      child: DashboardScreen(repository: repos.dashboard, period: _period, changes: repos.changes, onOpenTransactions: _openTransactions),
                    ),
                  if (_opened.contains(MobileTab.wallets))
                    _TabLayer(
                      key: const ValueKey(MobileTab.wallets),
                      active: _tab == MobileTab.wallets,
                      child: WalletsScreen(period: _period, changes: repos.changes),
                    ),
                  if (_opened.contains(MobileTab.assistant))
                    _TabLayer(
                      key: const ValueKey(MobileTab.assistant),
                      active: _tab == MobileTab.assistant,
                      child: AiScreen(shown: _tab == MobileTab.assistant, keyboard: keyboard),
                    ),
                  if (_opened.contains(MobileTab.more))
                    _TabLayer(
                      key: const ValueKey(MobileTab.more),
                      active: _tab == MobileTab.more,
                      child: MoreScreen(session: widget.session),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Extra entries of the «+» menu (the obligations modules register theirs: a loan, a debt…).
final List<QuickAction> quickAddExtras = [];

/// A wallet movement managed by another module (a loan, a debt, an association…): opens it there.
void openMovement(BuildContext context, LedgerMovement m) {
  final opener = movementOpeners[m.kind];
  if (opener != null) {
    opener(context, m);
  } else {
    showProblem(context, context.t('هذه الحركة تُدار من نسخة الويب حالياً'));
  }
}

/// Modules register how to open the movements they manage.
final Map<MovementKind, void Function(BuildContext context, LedgerMovement movement)> movementOpeners = {};

/// One tab. Switching is instant: a cross-fade would draw two whole screens
/// through an offscreen layer for its duration — too costly on mid-range
/// phones; a tab's content has its own entrance the first time. A hidden tab
/// is offstage: it neither paints, ticks, takes touches nor speaks to screen
/// readers — but keeps its state (scroll position, filters, the conversation
/// open in «عم فلوس»). Known by its tab: the layers before it join the stack
/// as their tabs are first opened, and would take its place otherwise.
class _TabLayer extends StatelessWidget {
  const _TabLayer({required ValueKey<MobileTab> super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !active,
    child: TickerMode(
      enabled: active,
      child: RepaintBoundary(child: child),
    ),
  );
}
