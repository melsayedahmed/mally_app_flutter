import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/month_swipe.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import '../transactions/tx_form_screen.dart';
import '../transactions/widgets/details_sheet.dart';
import '../transactions/widgets/transfer_sheet.dart';
import '../transactions/widgets/tx_row.dart' show MovementIcon;
import 'consolidation.dart';
import 'instruments.dart';
import 'wallet_form_screen.dart';
import 'wallet_settings.dart';
import '../../data/more/more_repositories.dart' show WalletTrend;
import 'wallet_card.dart' show MiniTrend;
import 'wallets_screen.dart' show walletIcon;

/// One wallet (web MobileWalletDetail): its balance, what to do with it, and
/// its month as a statement (كشف حساب) — carried forward, each movement with
/// the balance after it, the closing balance. Swipe the summary for another month.
class WalletDetailScreen extends StatefulWidget {
  const WalletDetailScreen({super.key, required this.wallet, required this.period});

  final Wallet wallet;
  final SelectedPeriod period;

  @override
  State<WalletDetailScreen> createState() => _WalletDetailScreenState();
}

class _WalletDetailScreenState extends State<WalletDetailScreen> {
  late MonthPeriod _month = widget.period.value;
  late Wallet _wallet = widget.wallet;
  WalletStatement? _statement;
  String? _error;
  bool _loading = true;
  int _request = 0;

  /// The statement's movements shown so far, newest first: [statementPage] at a time («عرض المزيد»).
  static const statementPage = 25;
  int _shown = statementPage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      Repos.of(context).changes.addListener(_load);
    });
  }

  late final _repos = Repos.of(context);

  @override
  void dispose() {
    _repos.changes.removeListener(_load);
    super.dispose();
  }

  WalletTrend? _trend;
  bool _trendLoading = true;

  Future<void> _loadTrend() async {
    try {
      final all = await _repos.parity.walletExtras.trends();
      if (mounted) setState(() => (_trend = all[_wallet.id], _trendLoading = false));
    } catch (_) {
      if (mounted) setState(() => _trendLoading = false);
    }
  }

  Future<void> _load() async {
    if (_trendLoading && _trend == null) _loadTrend();
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _repos.wallets.statement(_wallet.id, year: _month.year, month: _month.month);
      if (!mounted || request != _request) return;
      setState(() {
        _statement = s;
        _wallet = s.wallet;
        _loading = false;
      });
    } on WriteFailure catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message;
      });
    }
  }

  void _step(int step) {
    final next = _month.shift(step);
    if (step > 0 && !next.isBefore(MonthPeriod.of(DateTime.now()).shift(1))) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _month = next;
      _shown = statementPage;
    });
    _load();
  }

  Future<void> _edit() async {
    final message = await openWalletForm(context, wallet: _wallet);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _delete() async {
    final hasRecords = _wallet.usageCount > 0;
    final ok = await confirmAction(
      context,
      title: context.t(hasRecords ? 'أرشفة المحفظة' : 'حذف المحفظة'),
      message: context.t(hasRecords ? 'المحفظة عليها عمليات، لذا ستُؤرشف بدلاً من الحذف: يبقى سجلها كما هو ولا تظهر في الاختيارات.' : 'ستُحذف المحفظة نهائياً.'),
      confirmLabel: context.t(hasRecords ? 'أرشفة' : 'حذف'),
    );
    if (!ok || !mounted) return;
    try {
      await _repos.wallets.delete(_wallet.id);
      _repos.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      showDone(context, context.t(hasRecords ? 'تمت أرشفة المحفظة' : 'تم حذف المحفظة'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  void _open(StatementLine line) {
    final m = line.movement;
    switch (m.kind) {
      case MovementKind.income || MovementKind.expense:
        showTxDetails(context, _repos.transactions.fetchRecord(m.kind == MovementKind.income ? TxKind.income : TxKind.expense, m.sourceId));
      case MovementKind.transferIn || MovementKind.transferOut:
        showTransferDetails(context, m.sourceId);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = _wallet;
    final color = Color(w.color);
    return Scaffold(
      body: AmbientBackground(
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
                elevation: 0,
                scrolledUnderElevation: 0,
                title: Text(w.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
                actions: [
                  if (!w.isCreditCard) ...[
                    IconButton(tooltip: context.t('تعديل'), onPressed: _edit, icon: Icon(LucideIcons.pencil, size: 20, color: p.text)),
                    IconButton(tooltip: context.t(w.usageCount > 0 ? 'أرشفة' : 'حذف'), onPressed: w.status == 'archived' ? null : _delete, icon: Icon(w.usageCount > 0 ? LucideIcons.archive : LucideIcons.trash2, size: 20, color: p.text)),
                  ],
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                sliver: SliverList.list(children: [
                  HeroSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          IconTile(icon: walletIcon(w.type), background: color.withValues(alpha: 0.18), foreground: p.isDark ? Color.lerp(color, Colors.white, 0.35)! : color, size: 36, iconSize: 18, radius: 12),
                          const SizedBox(width: 10),
                          Expanded(child: Text([context.t(w.type.label), w.currency, if (w.isSavings) context.t('ادخار')].join(' · '), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textMuted))),
                        ]),
                        const SizedBox(height: 12),
                        Text(context.t('الرصيد الحالي'), style: TextStyle(fontSize: 13, color: p.textMuted)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: MoneyText(w.balance, currency: w.currency, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: w.balance.isNegative ? p.expense : p.textStrong, letterSpacing: -0.6)),
                        ),
                        if (!w.isCreditCard && w.isActive) ...[
                          const SizedBox(height: 14),
                          Row(children: [
                            for (final (kind, icon, tone) in [
                              (FormKind.expense, LucideIcons.arrowUpRight, p.expense),
                              (FormKind.income, LucideIcons.arrowDownLeft, p.income),
                              (FormKind.transfer, LucideIcons.arrowLeftRight, const Color(0xFF0284C7)),
                            ]) ...[
                              if (kind != FormKind.expense) const SizedBox(width: 8),
                              Expanded(
                                child: _Action(
                                  icon: icon,
                                  tone: tone,
                                  label: context.t(kind.label),
                                  onTap: () async {
                                    final message = await openTxForm(context, kind: kind, walletId: w.id);
                                    if (message != null && context.mounted) showDone(context, context.t(message));
                                  },
                                ),
                              ),
                            ],
                          ]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassSurface(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('اتجاه الرصيد'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)),
                      const SizedBox(height: 8),
                      MiniTrend(trend: _trend, loading: _trendLoading, height: 56),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  WalletSettingsSection(key: ValueKey('settings-${w.id}-${w.hashCode}'), wallet: w, onEdit: w.isCreditCard ? null : _edit),
                  // The cards and apps that reach this wallet's money (no balance of their own; none on a credit card).
                  if (!w.isCreditCard) ...[
                    const SizedBox(height: 12),
                    WalletInstrumentsSection(key: ValueKey('instruments-${w.id}'), wallet: w),
                    const SizedBox(height: 12),
                    WalletConsolidationsSection(key: ValueKey('merges-${w.id}'), wallet: w),
                  ],
                  const SizedBox(height: 16),
                  MonthSwipe(
                    onStep: _step,
                    canGoNext: _month.isBefore(MonthPeriod.of(DateTime.now())),
                    child: _summary(context),
                  ),
                  const SizedBox(height: 14),
                ]),
              ),
              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: _lines(context)),
              SliverToBoxAdapter(child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final p = context.palette;
    final s = _statement;
    final muted = TextStyle(fontSize: 12, color: p.textMuted);
    Widget cell(String label, Widget value) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(context.t(label), style: muted), const SizedBox(height: 2), FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: value)]));
    final style = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong);
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.chevronRight, size: 16, color: p.textFaint),
              Expanded(child: Text(context.t('كشف حساب {0}', [context.monthLabel(_month.year, _month.month)]), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.text))),
              Icon(LucideIcons.chevronLeft, size: 16, color: p.textFaint),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedOpacity(
            opacity: _loading && s != null ? 0.5 : 1,
            duration: context.motion(Motion.fast),
            child: s == null
                ? const Shimmer(child: SkeletonBox(height: 40))
                : Row(children: [
                    cell('رصيد أول الشهر', MoneyText(s.carriedForward, currency: _wallet.currency, style: style)),
                    cell('داخل', MoneyText(s.inflow, signed: true, currency: _wallet.currency, style: style.copyWith(color: p.income))),
                    cell('خارج', MoneyText(-s.outflow, signed: true, currency: _wallet.currency, style: style)),
                    cell('رصيد آخر الشهر', MoneyText(s.closingBalance, currency: _wallet.currency, style: style)),
                  ]),
          ),
        ],
      ),
    );
  }

  Widget _lines(BuildContext context) {
    final p = context.palette;
    final s = _statement;
    if (_error != null && s == null) {
      return SliverToBoxAdapter(child: GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load)));
    }
    if (s == null) return const SliverToBoxAdapter(child: Shimmer(child: Column(children: [SkeletonBox(height: 64, radius: 16), SizedBox(height: 8), SkeletonBox(height: 64, radius: 16)])));
    if (s.lines.isEmpty) {
      return SliverToBoxAdapter(child: GlassSurface(child: StateMessage(icon: LucideIcons.arrowLeftRight, title: context.t('لا توجد حركات في {0}', [context.monthLabel(_month.year, _month.month)]))));
    }
    // Newest first on the phone; each line keeps the balance after it. A page at a time, the rest on «عرض المزيد».
    final all = s.lines.reversed.toList();
    final lines = all.take(_shown).toList();
    final left = all.length - lines.length;
    return SliverMainAxisGroup(slivers: [
      DecoratedSliver(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white,
          border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : p.divider),
        ),
        sliver: SliverList.separated(
          itemCount: lines.length,
          separatorBuilder: (_, _) => Padding(padding: const EdgeInsetsDirectional.only(start: 66), child: Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider)),
          itemBuilder: (context, i) => _StatementRow(line: lines[i], currency: _wallet.currency, onTap: () => _open(lines[i])),
        ),
      ),
      if (all.length > statementPage)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(children: [
              Text(context.t('{0} من {1} حركة', [lines.length, all.length]), style: TextStyle(fontSize: 12, color: p.textFaint)),
              if (left > 0)
                TextButton.icon(
                  onPressed: () => setState(() => _shown += statementPage),
                  icon: const Icon(LucideIcons.chevronDown, size: 18),
                  label: Text(context.t('عرض المزيد ({0})', [left < statementPage ? left : statementPage])),
                ),
            ]),
          ),
        ),
    ]);
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap, required this.tone});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.light,
      semanticLabel: label,
      child: Container(
        height: 72,
        decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.cardBorder)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 32, height: 32, decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 18, color: tone)),
          const SizedBox(height: 6),
          ExcludeSemantics(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong))),
        ]),
      ),
    );
  }
}

class _StatementRow extends StatelessWidget {
  const _StatementRow({required this.line, required this.currency, required this.onTap});

  final StatementLine line;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = line.movement;
    final title = line.counterpart == null ? context.t(m.kind.label) : '${context.t(m.kind.label)} · ${line.counterpart}';
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              MovementIcon(kind: m.kind),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                    Text([context.shortDate(m.date), ?instrumentLine(context, m.instrumentName), ?m.description].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(line.signedAmount, signed: true, currency: currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: line.signedAmount.isNegative ? p.text : p.income)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${context.t('الرصيد')} ', style: TextStyle(fontSize: 10.5, color: p.textFaint)),
                    MoneyText(line.balanceAfter, currency: currency, style: TextStyle(fontSize: 10.5, color: p.textFaint)),
                  ]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
