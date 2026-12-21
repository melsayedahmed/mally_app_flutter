import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/dashboard/dashboard_models.dart';
import '../../data/dashboard/dashboard_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/shell/bottom_nav.dart';
import '../../ui/shell/mobile_header.dart';
import '../../ui/widgets/demo_notice.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/month_swipe.dart';
import '../../ui/widgets/states.dart';
import '../../app/app_shell.dart' show openMovement;
import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../data/transactions/transaction_models.dart';
import '../transactions/widgets/details_sheet.dart';
import '../transactions/widgets/transfer_sheet.dart';
import '../../ui/widgets/feedback.dart';
import '../smart/journey_kit.dart';
import '../sms/bank_sms_screen.dart';
import '../smart/journey_screen.dart';
import '../wallets/wallet_form_screen.dart';
import '../year_review/home_banner.dart';
import 'dashboard_controller.dart';
import 'widgets/daily_spending.dart';
import 'widgets/month_summary.dart';
import 'widgets/sections.dart';

/// The dashboard on a phone, money first: the month summary (swipe it for
/// another month) → latest transactions by day → upcoming → budget alerts →
/// the journey → the demo notice. One CustomScrollView: a pinned header,
/// lazily built lists, the sections below the fold built a frame after the
/// first, content gliding under the bottom bar.
/// The month is the app's [SelectedPeriod] (shared with «العمليات»); the
/// bottom bar and «المزيد» belong to the app shell.
/// Entry points to screens of later phases say so instead of opening anything.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.repository, required this.period, required this.onOpenTransactions, this.changes});

  final DashboardRepository repository;
  final SelectedPeriod period;

  /// «الكل» of the latest transactions: the «العمليات» tab.
  final VoidCallback onOpenTransactions;

  /// Bumped after any save anywhere: the figures refresh in place.
  final Listenable? changes;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardController _controller;

  /// The figures count up on the first load only; refreshes and other months show at once.
  bool _countedUp = false;

  /// Sections below the fold wait one frame, so the first dashboard frame builds only what shows.
  bool _restReady = false;

  /// The swipe hint under the card, until the first swipe.
  bool _swipedOnce = false;

  /// The last month step (−1 / +1): the side the new card slides in from.
  int _lastStep = -1;

  late MonthPeriod _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.period.value;
    _controller = DashboardController(widget.repository, year: _shown.year, month: _shown.month)
      ..onMonthFailed = ((year, month) {
        widget.period.value = MonthPeriod(year, month);
      })
      ..load();
    widget.period.addListener(_onPeriod);
    widget.changes?.addListener(_controller.refresh);
  }

  @override
  void dispose() {
    widget.period.removeListener(_onPeriod);
    widget.changes?.removeListener(_controller.refresh);
    _controller.dispose();
    super.dispose();
  }

  void _later() => showLaterPhase(context);

  /// «رحلتي المالية»: level, challenges, achievements, leaderboard (on [challenges], the challenges tab).
  void _openJourney({bool challenges = false}) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProgressScreen(initialTab: challenges ? 1 : 0)));

  void _link(String path) => moduleLinks[path] == null ? _later() : moduleLinks[path]!(context, Uri.parse(path));

  /// A movement of the month: its record where the app shows it, else the module that manages it.
  void _openMovement(LedgerMovement m) {
    final repos = Repos.of(context);
    switch (m.kind) {
      case MovementKind.income || MovementKind.expense:
        showTxDetails(context, repos.transactions.fetchRecord(m.kind == MovementKind.income ? TxKind.income : TxKind.expense, m.sourceId));
      case MovementKind.transferIn || MovementKind.transferOut:
        showTransferDetails(context, m.sourceId);
      default:
        openMovement(context, m);
    }
  }

  void _openUpcoming(UpcomingItem item) {
    switch (item.kind) {
      case UpcomingKind.association:
        moduleLinks['/associations']?.call(context, Uri.parse('/associations'));
      case UpcomingKind.payday:
        _link('/payday');
      case UpcomingKind.certificateReturn:
        _link('/certificates');
    }
  }

  /// The month changed (here or on another tab): the new card slides in from its side.
  void _onPeriod() {
    final next = widget.period.value;
    if (next == _shown) return;
    setState(() {
      _lastStep = next.isBefore(_shown) ? -1 : 1;
      _shown = next;
    });
    _controller.showMonth(next.year, next.month);
  }

  @override
  Widget build(BuildContext context) {
    return AmbientBackground(
      child: ValueListenableBuilder<DashboardState>(
        valueListenable: _controller,
        builder: (context, state, _) => _scrollView(context, state),
      ),
    );
  }

  Widget _scrollView(BuildContext context, DashboardState state) {
    final width = MediaQuery.sizeOf(context).width;
    final gutter = width < 360 ? 12.0 : 16.0;
    final bottomSpace = MallyBottomNav.height + MediaQuery.paddingOf(context).bottom + 36;
    final header = DashboardHeaderSliver(
      periodLabel: context.monthLabel(_controller.year, _controller.month),
    );
    final content = switch (state) {
      DashboardLoading() => <Widget>[SliverPadding(padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 0), sliver: const SliverToBoxAdapter(child: _DashboardSkeleton()))],
      DashboardFailed(:final message) => <Widget>[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: Entrance(
                index: 0,
                child: StateMessage(
                  icon: LucideIcons.cloudOff,
                  tone: StateTone.error,
                  title: context.t('تعذر تحميل البيانات'),
                  description: context.t(message),
                  actionLabel: context.t('إعادة المحاولة'),
                  onAction: _controller.load,
                ),
              ),
            ),
          ),
        ],
      DashboardLoaded(:final data, :final switching) => _loaded(context, data, gutter, switching),
    };
    // A new state (loading → figures) gets its own entrance; a refresh keeps the screen still.
    return EntranceScope(
      key: ValueKey(state.runtimeType),
      child: RefreshIndicator(
        onRefresh: _controller.refresh,
        edgeOffset: DashboardHeaderSliver.height + MediaQuery.paddingOf(context).top,
        color: context.palette.brandText,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [header, ...content, SliverToBoxAdapter(child: SizedBox(height: bottomSpace))],
        ),
      ),
    );
  }

  void _shiftMonth(int step) {
    if (!widget.period.shift(step)) {
      HapticFeedback.lightImpact(); // no later month to show
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _swipedOnce = true);
  }

  List<Widget> _loaded(BuildContext context, DashboardData data, double gutter, bool switching) {
    Widget box(int index, Widget child, {double top = 0}) => Padding(padding: EdgeInsets.only(top: top), child: Entrance(index: index, child: child));
    final countUp = !_countedUp;
    if (!_restReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _restReady = _countedUp = true);
      });
    }

    if (data.walletCount == 0) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
          sliver: SliverList.list(children: [
            box(
              0,
              top: 8,
              StateMessage(
                icon: LucideIcons.wallet,
                tone: StateTone.brand,
                title: context.t('مرحباً بك في مالي'),
                description: context.t('ابدأ بإضافة محفظتك الأولى. كل الأرصدة والتقارير تُحسب تلقائياً من العمليات التي تسجلها.'),
                actionLabel: context.t('إضافة محفظة'),
                onAction: () async {
                  final m = await openWalletForm(context);
                  if (m != null && context.mounted) showDone(context, context.t(m));
                },
              ),
            ),
            if (data.isDemo) box(1, top: 16, const DemoNotice(message: 'هذه الأرقام تجريبية للمراجعة البصرية فقط، وليست بيانات حسابك.')),
          ]),
        ),
      ];
    }

    final ltr = Directionality.of(context) == TextDirection.ltr;
    final slide = (_lastStep < 0 ? -0.06 : 0.06) * (ltr ? 1 : -1);
    final card = MonthSwipe(
      onStep: _shiftMonth,
      canGoNext: widget.period.canGoNext,
      child: AnimatedOpacity(
          opacity: switching ? 0.55 : 1,
          duration: context.motion(Motion.fast),
          child: AnimatedSwitcher(
            duration: context.motion(Motion.medium),
            switchInCurve: Motion.easeOutSoft,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(position: animation.drive(Tween(begin: Offset(slide, 0), end: Offset.zero)), child: child),
            ),
            layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
            child: MonthSummaryCard(
              key: ValueKey(data.year * 100 + data.month),
              data: data,
              countUp: countUp,
              onIncome: widget.onOpenTransactions,
              onExpenses: widget.onOpenTransactions,
              onCards: () => moduleLinks['/credit-cards']?.call(context, Uri.parse('/credit-cards')),
            ),
          ),
      ),
    );

    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
        sliver: SliverList.list(children: [
          box(0, top: 8, card),
          // Records suggested from bank messages, waiting for the user (never in the demo).
          if (!data.isDemo) const BankSmsBanner(),
          if (!_swipedOnce) box(1, const _SwipeHint()),
          // The administrator's banner (e.g. «ملخص السنة»), above «أحدث العمليات» — the app only.
          HomeBanner(stamp: identityHashCode(data)),
          box(2, top: _swipedOnce ? 22 : 10, SectionHeader(title: context.t('أحدث العمليات'), actions: [SectionLink(label: context.t('الكل'), onTap: widget.onOpenTransactions)])),
          const SizedBox(height: 6),
        ]),
      ),
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        sliver: SliverEntrance(index: 2, sliver: RecentActivitySliver(entries: data.recent, onEntry: _openMovement)),
      ),
      if (_restReady)
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          sliver: SliverList.list(children: [
            // The month's expenses day by day (the web's «المصروف اليومي»); nothing when the server sent no days.
            if (data.days.isNotEmpty) ...[
              box(3, top: 22, SectionHeader(title: context.t('المصروف اليومي'))),
              const SizedBox(height: 6),
              box(3, DailySpendingCard(days: data.days, currency: data.currency)),
            ],
            box(
              3,
              top: 22,
              SectionHeader(title: context.t('القادم'), actions: [SectionLink(label: context.t('يوم القبض'), onTap: () => _link('/payday')), SectionLink(label: context.t('التقويم المالي'), onTap: () => _link('/calendar'))]),
            ),
            const SizedBox(height: 6),
            box(3, UpcomingCard(items: data.upcoming, onItem: _openUpcoming)),
            box(4, top: 22, SectionHeader(title: context.t('تنبيهات الميزانية'), actions: [SectionLink(label: context.t('الميزانية'), onTap: () => _link('/budget'))])),
            const SizedBox(height: 6),
            box(4, BudgetAlertsCard(summary: data.budget, alerts: data.budgetAlerts)),
            box(5, top: 22, SectionHeader(title: context.t('رحلتي المالية'), actions: [SectionLink(label: context.t('التفاصيل'), onTap: () => _openJourney())])),
            const SizedBox(height: 6),
            // The web's journey card from the server; the demo keeps its sample row.
            box(5, data.isDemo ? JourneyRow(journey: data.journey, onTap: _openJourney) : JourneyCard(onOpen: (_, {challenges = false}) => _openJourney(challenges: challenges))),
            if (data.isDemo) box(6, top: 22, const DemoNotice(message: 'هذه الأرقام تجريبية للمراجعة البصرية فقط، وليست بيانات حسابك.')),
          ]),
        ),
    ];
  }
}

/// The dashboard's shape while it loads (web MobileDashboardSkeleton), under one shimmer.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.t('جارٍ تحميل لوحة التحكم'),
      child: const ExcludeSemantics(
        child: Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonBox(height: 44, radius: 16),
              SizedBox(height: 14),
              SkeletonBox(height: 300, radius: 24),
              SizedBox(height: 12),
              SkeletonBox(height: 68, radius: 18),
              SizedBox(height: 26),
              SkeletonBox(width: 140, height: 18, radius: 6),
              SizedBox(height: 14),
              _RowBone(),
              _RowBone(),
              _RowBone(),
              _RowBone(),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowBone extends StatelessWidget {
  const _RowBone();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SkeletonBox(width: 40, height: 40, radius: 13),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkeletonBox(width: 150, height: 12), SizedBox(height: 8), SkeletonBox(width: 90, height: 10)])),
            SkeletonBox(width: 70, height: 14),
          ],
        ),
      );
}

/// «‹ اسحب لتغيير الشهر ›» under the card, until the first swipe.
class _SwipeHint extends StatelessWidget {
  const _SwipeHint();

  @override
  Widget build(BuildContext context) {
    final color = context.palette.textFaint;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.chevronLeft, size: 14, color: color),
            const SizedBox(width: 4),
            Text(context.t('اسحب لتغيير الشهر'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 14, color: color),
          ],
        ),
      ),
    );
  }
}
