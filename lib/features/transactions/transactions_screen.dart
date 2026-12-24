import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/transactions/transactions_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/shell/mobile_header.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/month_swipe.dart';
import '../../ui/widgets/states.dart';
import '../dashboard/widgets/sections.dart' show glassListDecoration;
import 'transactions_controller.dart';
import 'widgets/details_sheet.dart';
import 'widgets/filter_sheet.dart';
import 'widgets/transactions_skeleton.dart';
import 'widgets/tx_row.dart';
import 'widgets/tx_summary.dart';
import 'widgets/transfer_sheet.dart';
import 'widgets/tx_toolbar.dart';

/// «العمليات» (from «المزيد», the dashboard or a link; web MobileTransactions): the month's movements in
/// one list grouped by day, with search, type chips and a filter sheet; the
/// month's totals on top (swipe them for another month). One CustomScrollView:
/// the header and the search bar pinned, each day a lazily built sliver list,
/// the next page of income / expenses loaded as the end comes near.
/// Every part listens to its own notifier, so typing, filtering or a new page
/// rebuilds only the part that shows it.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.repository, required this.period, required this.onAdd, this.onOpenMovement, this.changes});

  final TransactionsRepository repository;
  final SelectedPeriod period;
  final VoidCallback onAdd;

  /// A movement managed by another module (a loan, a debt, an association…): opens it there.
  final ValueChanged<LedgerMovement>? onOpenMovement;

  /// Bumped after any save anywhere: the list and totals refresh.
  final Listenable? changes;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late final TransactionsController _controller;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = TransactionsController(widget.repository, widget.period)
      ..translate = _translate
      ..start();
    // «مسح الفلاتر» empties the search box too.
    _controller.filters.addListener(_syncSearch);
    widget.changes?.addListener(_controller.refresh);
  }

  String _translate(String arabic) => mounted ? context.t(arabic) : arabic;

  void _syncSearch() {
    final text = _controller.filters.value.search;
    if (_search.text != text) _search.text = text;
  }

  @override
  void dispose() {
    _controller.filters.removeListener(_syncSearch);
    widget.changes?.removeListener(_controller.refresh);
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  void _step(int step) {
    if (!widget.period.shift(step)) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
  }

  void _open(TxListItem item) {
    switch (item) {
      case RecordItem(:final record):
        showTxDetails(context, Future.value(record));
      case MovementItem(:final movement) when movement.kind == MovementKind.income || movement.kind == MovementKind.expense:
        // The record is read first (web: GET /income/:id or /expenses/:id).
        final kind = movement.kind == MovementKind.income ? TxKind.income : TxKind.expense;
        showTxDetails(context, widget.repository.fetchRecord(kind, movement.sourceId));
      case MovementItem(:final movement) when movement.kind == MovementKind.transferIn || movement.kind == MovementKind.transferOut:
        showTransferDetails(context, movement.sourceId);
      case MovementItem(:final movement):
        widget.onOpenMovement?.call(movement);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 900) _controller.loadMore();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gutter = width < 360 ? 12.0 : 16.0;
    final top = MediaQuery.paddingOf(context).top;
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104; // the last row clear of the «+»
    return AmbientBackground(
      child: EntranceScope(
        child: RefreshIndicator(
          onRefresh: _controller.refresh,
          edgeOffset: DashboardHeaderSliver.height + top + TxToolbarSliver.extent,
          color: context.palette.brandText,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                ValueListenableBuilder<MonthPeriod>(
                  valueListenable: widget.period,
                  builder: (context, period, _) => DashboardHeaderSliver(periodLabel: context.monthLabel(period.year, period.month), back: true),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter + 4, 6, gutter + 4, 0),
                  sliver: SliverToBoxAdapter(
                    child: Entrance(
                      index: 0,
                      child: Semantics(header: true, child: Text(context.t('العمليات'), style: TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w800, color: context.palette.textStrong, letterSpacing: -0.3))),
                    ),
                  ),
                ),
                TxToolbarSliver(controller: _controller, search: _search, gutter: gutter, onFilters: () => showFilterSheet(context, _controller)),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 0),
                  sliver: SliverToBoxAdapter(
                    child: Entrance(
                      index: 1,
                      child: ValueListenableBuilder<SummaryState>(
                        valueListenable: _controller.summary,
                        builder: (context, state, _) {
                          final p = widget.period.value;
                          return MonthSwipe(
                            onStep: _step,
                            canGoNext: widget.period.canGoNext,
                            child: TxMonthSummary(state: state, periodLabel: context.monthLabel(p.year, p.month), demo: widget.repository.isDemo, onRetry: _controller.refresh),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  sliver: SliverEntrance(
                    index: 2,
                    sliver: ValueListenableBuilder<ResultsState>(
                      valueListenable: _controller.results,
                      builder: (context, state, _) => _results(context, state),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: bottomSpace)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context, ResultsState state) {
    return switch (state) {
      ResultsLoading() => const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 18), child: TransactionsSkeleton())),
      ResultsFailed(:final message) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: GlassSurface(
              child: StateMessage(
                icon: LucideIcons.cloudOff,
                tone: StateTone.error,
                title: context.t('تعذر تحميل البيانات'),
                description: context.t(message),
                actionLabel: context.t('إعادة المحاولة'),
                onAction: _controller.retry,
              ),
            ),
          ),
        ),
      ResultsReady() => SliverAnimatedOpacity(
          opacity: state.stale ? 0.55 : 1,
          duration: context.motion(Motion.fast),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: _ResultsLine(state: state, controller: _controller)),
              if (state.fromLedger) SliverToBoxAdapter(child: _LedgerNotice(capped: state.capped)),
              if (state.isEmpty)
                SliverToBoxAdapter(child: _empty(context))
              else
                _FadeIn(
                  key: ValueKey(state.generation),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      for (final group in state.groups) ...[
                        SliverToBoxAdapter(child: DayHeading(date: group.date, count: group.items.length, now: DateTime.now())),
                        DecoratedSliver(
                          decoration: glassListDecoration(context),
                          sliver: SliverList.separated(
                            itemCount: group.items.length,
                            separatorBuilder: (_, _) => const _RowDivider(),
                            itemBuilder: (context, i) {
                              final item = group.items[i];
                              return TxRow(item: item, onTap: () => _open(item));
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              SliverToBoxAdapter(child: _Footer(state: state, onRetry: _controller.retry, onLoadMore: _controller.loadMore)),
            ],
          ),
        ),
    };
  }

  Widget _empty(BuildContext context) {
    final filtered = _controller.filters.value.any;
    final p = widget.period.value;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GlassSurface(
        child: filtered
            ? StateMessage(
                icon: LucideIcons.searchX,
                title: context.t('لا توجد نتائج'),
                description: context.t('لا توجد عمليات تطابق الفلاتر الحالية. غيّر الفلاتر أو امسحها لعرض كل العمليات.'),
                actionLabel: context.t('مسح الفلاتر'),
                onAction: _controller.clearAll,
              )
            : StateMessage(
                icon: LucideIcons.arrowLeftRight,
                tone: StateTone.brand,
                title: context.t('لا توجد عمليات في {0}', [context.monthLabel(p.year, p.month)]),
                description: context.t('سجّل دخلاً أو مصروفاً ليظهر هنا.'),
                actionLabel: context.t('إضافة مصروف'),
                onAction: widget.onAdd,
              ),
      ),
    );
  }
}

/// The row divider of these lists: past the icon tile.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 66),
        child: Divider(height: 1, thickness: 1, color: context.palette.isDark ? const Color(0x0FFFFFFF) : context.palette.divider),
      );
}

/// «{n} عملية · totals» and «مسح الفلاتر».
class _ResultsLine extends StatelessWidget {
  const _ResultsLine({required this.state, required this.controller});

  final ResultsReady state;
  final TransactionsController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 0, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Wrap(
                  spacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.t('{0} عملية', [context.count(state.total)]), style: style),
                    if (state.totals != null && state.total > 0)
                      for (final t in state.totals!) ...[
                        Text('·', style: style),
                        MoneyText(t.amount, currency: t.currency, style: style.copyWith(fontWeight: FontWeight.w800, color: p.text)),
                      ],
                  ],
                ),
              ),
            ),
            ValueListenableBuilder<TxFilters>(
              valueListenable: controller.filters,
              builder: (context, f, _) => AnimatedSwitcher(
                duration: context.motion(Motion.fast),
                child: f.any
                    ? Pressable(
                        key: const ValueKey('clear'),
                        onTap: controller.clearAll,
                        scale: 0.94,
                        haptic: PressHaptic.selection,
                        child: SizedBox(
                          height: 44,
                          child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(context.t('مسح الفلاتر'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.brandText)))),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The movements feed has a limit: always said, and said loudly once it is reached.
class _LedgerNotice extends StatelessWidget {
  const _LedgerNotice({required this.capped});

  final bool capped;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = capped ? (p.warningSoft, p.warning) : (p.neutralSoft, p.textMuted);
    final limit = context.count(ledgerLimit);
    return Semantics(
      liveRegion: capped,
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(LucideIcons.info, size: 15, color: fg)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                capped
                    ? context.t('وصل هذا الشهر إلى الحد: تُعرض أحدث {0} حركة فقط، والحركات الأقدم في الشهر لا تظهر هنا. اختر «مصروفات» أو «دخل» لعرض كل عملياتهما.', [limit])
                    : context.t('تعرض هذه القائمة حتى {0} حركة في الشهر، الأحدث أولاً. البحث هنا في الوصف واسم المحفظة؛ للبحث الكامل وكل العمليات اختر «مصروفات» أو «دخل».', [limit]),
                style: TextStyle(fontSize: 11.5, height: 1.6, fontWeight: capped ? FontWeight.w700 : FontWeight.w400, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Under the list: the next page loading, or its retry.
class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.onRetry, required this.onLoadMore});

  final ResultsReady state;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Built = the end of the list is on (or near) the screen: ask for the next page now. A short first page
    // never scrolls, so waiting for a scroll left the spinner turning with nothing loading.
    if (state.hasMore && !state.loadingMore && !state.loadMoreFailed && !state.stale) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
    }
    if (state.loadMoreFailed) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Center(
          child: Pressable(
            onTap: onRetry,
            scale: 0.95,
            haptic: PressHaptic.light,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: p.expenseSoft, borderRadius: BorderRadius.circular(22)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.rotateCw, size: 16, color: p.expense),
                  const SizedBox(width: 8),
                  Text(context.t('تعذر تحميل المزيد — إعادة المحاولة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.expense)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (state.hasMore || state.loadingMore) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Center(
          child: Semantics(
            label: context.t('جارٍ تحميل المزيد'),
            child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: p.brandText)),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// A new result set fades in (a page appended keeps the same key: no fade).
class _FadeIn extends StatefulWidget {
  const _FadeIn({super.key, required this.sliver});

  final Widget sliver;

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.medium);
  late final CurvedAnimation _curve = CurvedAnimation(parent: _controller, curve: Motion.easeOutSoft);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SliverFadeTransition(opacity: _curve, sliver: widget.sliver);
}
