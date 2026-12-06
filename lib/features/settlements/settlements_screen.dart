import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'settlement_detail_screen.dart';
import 'settlement_form_screen.dart';

/// «السلف والديون» (web LoansPage / DebtsPage on a phone): what is still owed
/// — to you (loans you gave) or by you (debts) — the month's flows, then every
/// record with how much is left, open first. Add, open, repay.
class SettlementsScreen extends StatefulWidget {
  const SettlementsScreen({super.key, this.kind = SettlementKind.loan});

  final SettlementKind kind;

  @override
  State<SettlementsScreen> createState() => _SettlementsScreenState();
}

class _SettlementsScreenState extends State<SettlementsScreen> {
  late SettlementKind _kind = widget.kind;
  String? _status = 'open';
  SettlementSummary? _summary;
  List<Settlement>? _items;
  String? _error;
  int _request = 0;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _repos.changes.addListener(_load);
    });
  }

  @override
  void dispose() {
    _repos.changes.removeListener(_load);
    super.dispose();
  }

  MonthPeriod get _period => ShellNavigation.maybeOf(context)?.period.value ?? MonthPeriod.of(DateTime.now());

  Future<void> _load() async {
    final request = ++_request;
    setState(() => _error = null);
    try {
      final p = _period;
      final results = await Future.wait<Object>([_repos.settlements.summary(_kind, year: p.year, month: p.month), _repos.settlements.list(_kind, status: _status)]);
      if (!mounted || request != _request) return;
      setState(() {
        _summary = results[0] as SettlementSummary;
        _items = (results[1] as SettlementPage).items;
      });
    } on WriteFailure catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    }
  }

  void _switch(SettlementKind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _summary = null;
      _items = null;
    });
    _load();
  }

  Future<void> _add() async {
    final message = await openSettlementForm(context, kind: _kind);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final loan = _kind == SettlementKind.loan;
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
                scrolledUnderElevation: 0,
                title: Text(context.t('السلف والديون'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
                actions: [IconButton(tooltip: context.t(loan ? 'إضافة سلفة' : 'إضافة دين'), onPressed: _add, icon: Icon(LucideIcons.plus, color: p.brandText))],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                sliver: SliverList.list(children: [
                  Segmented<SettlementKind>(options: [(SettlementKind.loan, context.t('سلف أعطيتها')), (SettlementKind.debt, context.t('ديون عليّ'))], value: _kind, onChanged: _switch),
                  const SizedBox(height: 14),
                  _hero(context),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, children: [
                    for (final (s, l) in [('open', 'المفتوحة'), ('settled', 'المسددة'), (null, 'الكل')]) ChoicePill(label: context.t(l), selected: _status == s, onTap: () {
                      setState(() => _status = s);
                      _load();
                    }),
                  ]),
                  const SizedBox(height: 12),
                ]),
              ),
              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: _list(context)),
              SliverToBoxAdapter(child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final p = context.palette;
    final s = _summary;
    final loan = _kind == SettlementKind.loan;
    final color = loan ? p.income : p.cardDebt;
    return HeroSurface(
      child: s == null
          ? const Shimmer(child: SkeletonBox(height: 92, radius: 16))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t(loan ? 'سلف لم تُرد بعد' : 'ديون عليك لم تُسدد'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted)),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: AnimatedMoneyText(s.outstanding, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: color))),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  DotBadge(label: context.t('{0} مفتوحة', [s.openCount]), background: p.neutralSoft, foreground: p.text),
                  if (s.overdueCount > 0) DotBadge(label: context.t('{0} متأخر', [s.overdueCount]), background: p.expenseSoft, foreground: p.expense),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _flow(context, loan ? 'أعطيت هذا الشهر' : 'اقترضت هذا الشهر', s.monthPrincipal)),
                  Expanded(child: _flow(context, loan ? 'استرددت هذا الشهر' : 'سددت هذا الشهر', s.monthRepaid)),
                ]),
              ],
            ),
    );
  }

  Widget _flow(BuildContext context, String label, dynamic amount) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.t(label), style: TextStyle(fontSize: 12, color: p.textMuted)),
      MoneyText(amount, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
    ]);
  }

  Widget _list(BuildContext context) {
    final items = _items;
    if (items == null) {
      if (_error != null) return SliverToBoxAdapter(child: GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load)));
      return const SliverToBoxAdapter(child: Shimmer(child: Column(children: [SkeletonBox(height: 84, radius: 18), SizedBox(height: 10), SkeletonBox(height: 84, radius: 18)])));
    }
    final loan = _kind == SettlementKind.loan;
    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: GlassSurface(
          child: StateMessage(
            icon: loan ? LucideIcons.handCoins : LucideIcons.landmark,
            tone: StateTone.brand,
            title: context.t(loan ? 'لا توجد سلف' : 'لا توجد ديون'),
            description: context.t(loan ? 'سجّل سلفة أعطيتها لتتابع ما رُدّ منها.' : 'سجّل ديناً عليك لتتابع سداده.'),
            actionLabel: context.t(loan ? 'إضافة سلفة' : 'إضافة دين'),
            onAction: _add,
          ),
        ),
      );
    }
    return SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) => Entrance(index: i.clamp(0, 6), child: SettlementCard(settlement: items[i], onTap: () => openSettlement(context, items[i].kind, items[i].id))),
    );
  }
}

Future<void> openSettlement(BuildContext context, SettlementKind kind, int id) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettlementDetailScreen(kind: kind, id: id)));

/// A loan or a debt in a list: who, how much is left, a progress bar, the due date.
class SettlementCard extends StatelessWidget {
  const SettlementCard({super.key, required this.settlement, required this.onTap});

  final Settlement settlement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = settlement;
    final loan = s.kind == SettlementKind.loan;
    final share = s.principal.isZero ? 0.0 : s.settled.shareOf(s.principal);
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              IconTile(icon: loan ? LucideIcons.handCoins : (s.debtType == DebtType.installment ? LucideIcons.calendarClock : LucideIcons.landmark), background: loan ? p.incomeSoft : p.expenseSoft, foreground: loan ? p.income : p.expense),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.personName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text(
                    [
                      if (s.debtType == DebtType.installment) context.t('قرض بالتقسيط'),
                      if (s.dueDate != null && s.isOpen) '${context.t('الاستحقاق')} ${context.shortDate(s.dueDate!)}',
                      if (!s.isOpen) context.t(loan ? 'تم الاسترداد' : 'تم السداد'),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: s.isOverdue ? p.expense : p.textMuted, fontWeight: s.isOverdue ? FontWeight.w700 : FontWeight.w400),
                  ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(context.t('المتبقي'), style: TextStyle(fontSize: 10.5, color: p.textMuted)),
                MoneyText(s.remaining, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: s.isOpen ? p.textStrong : p.textMuted)),
              ]),
            ]),
            const SizedBox(height: 12),
            UsageBar(fraction: share, color: loan ? p.income : p.brandText, height: 6, semanticLabel: context.t('ما تم سداده')),
            const SizedBox(height: 6),
            Row(children: [
              Text('${s.settledPercent}%', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textMuted)),
              const Spacer(),
              Text('${context.t('من')} ', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
              MoneyText(s.principal, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            ]),
            if (s.isOverdue)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: AnimatedContainer(
                  duration: context.motion(Motion.fast),
                  child: DotBadge(label: context.t('متأخر'), background: p.expenseSoft, foreground: p.expense),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
