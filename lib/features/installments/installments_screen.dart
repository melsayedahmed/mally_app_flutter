import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/installments/installments_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import 'line_look.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'plan_detail_screen.dart';

Future<void> openPlan(BuildContext context, int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlanDetailScreen(id: id)));

/// «خطط التقسيط» (web CreditCardInstallmentsPage on a phone): what is left to
/// pay and the monthly commitment per currency, the next installments across
/// plans, then each plan with its progress. New plans start from a card.
class InstallmentsScreen extends StatefulWidget {
  const InstallmentsScreen({super.key});

  @override
  State<InstallmentsScreen> createState() => _InstallmentsScreenState();
}

const _statusFilters = [(null, 'كل الحالات'), ('open', 'مفتوحة (عليها متبقٍ)'), ('active', 'نشطة'), ('completed', 'مكتملة'), ('settled', 'سُددت مبكراً'), ('cancelled', 'ملغاة')];
const _durationFilters = [(null, null, 'كل المدد'), (1, 6, 'حتى 6 شهور'), (7, 12, '7 – 12 شهراً'), (13, 24, '13 – 24 شهراً'), (25, 120, 'أكثر من 24 شهراً')];

class _InstallmentsScreenState extends State<InstallmentsScreen> {
  InstallmentsOverview? _data;
  String? _error;
  PlanFilters _filters = const PlanFilters();
  bool _showFilters = false;

  /// Every card that has a plan (from the unfiltered list), for the card filter.
  final Map<int, String> _cards = {};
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

  Future<void> _load() async {
    try {
      final filters = _filters;
      final d = await _repos.installments.overview(filters);
      if (!mounted || filters != _filters) return;
      setState(() {
        _data = d;
        _error = null;
        if (filters.isEmpty) {
          for (final p in d.plans) {
            _cards[p.cardId] = p.cardName;
          }
        }
      });
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = _data;
    return Scaffold(
      appBar: AppBar(backgroundColor: p.background, surfaceTintColor: Colors.transparent, title: Text(context.t('خطط التقسيط'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
      body: AmbientBackground(
        child: RefreshIndicator(
          onRefresh: _load,
          color: p.brandText,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: d == null
                ? [
                    if (_error != null)
                      GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))
                    else
                      const Shimmer(child: Column(children: [SkeletonBox(height: 120, radius: 24), SizedBox(height: 14), SkeletonBox(height: 90, radius: 18)])),
                  ]
                : [
                    if (d.plans.isEmpty && _filters.isEmpty)
                      GlassSurface(child: StateMessage(icon: LucideIcons.calendarClock, tone: StateTone.brand, title: context.t('لا توجد خطط تقسيط'), description: context.t('قسّط مشترياتك من صفحة البطاقة: «شراء بالتقسيط».')))
                    else ...[
                      for (final t in d.totals)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: HeroSurface(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(context.t('المتبقي من الأقساط'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted)),
                              FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: AnimatedMoneyText(t.remaining, currency: t.currency, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: p.textStrong))),
                              const SizedBox(height: 10),
                              Row(children: [
                                Expanded(child: _fig(context, 'الالتزام الشهري', MoneyText(t.monthlyCommitment, currency: t.currency, style: _figStyle(p)))),
                                Expanded(child: _fig(context, 'مستحق هذا الشهر', MoneyText(t.dueThisMonth, currency: t.currency, style: _figStyle(p)))),
                                Expanded(child: _fig(context, 'متأخر', MoneyText(t.overdue, currency: t.currency, style: _figStyle(p).copyWith(color: t.overdue.isPositive ? p.expense : null)))),
                              ]),
                            ]),
                          ),
                        ),
                      if (d.upcoming.isNotEmpty) ...[
                        Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 8), child: Text(context.t('الأقساط القادمة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                        GlassSurface(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(children: [
                            for (final u in d.upcoming.take(5))
                              Pressable(
                                onTap: () => openPlan(context, u.planId),
                                scale: 0.985,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                  child: Row(children: [
                                    Builder(builder: (context) {
                                      final (bg, fg, _) = installmentLineLook(context, u.status, u.dueDate);
                                      return Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Text('${u.number}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)));
                                    }),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(u.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                                        Text('${u.cardName} · ${context.longDate(u.dueDate)}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                                      ]),
                                    ),
                                    MoneyText(u.remaining, currency: u.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                                  ]),
                                ),
                              ),
                          ]),
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
                        child: Row(children: [
                          Expanded(child: Text(context.t('الخطط'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                          TextButton.icon(
                            onPressed: () => setState(() => _showFilters = !_showFilters),
                            icon: Icon(LucideIcons.listFilter, size: 17, color: _filters.isEmpty ? p.textMuted : p.brandText),
                            label: Text(context.t(_filters.isEmpty ? 'فلترة' : 'فلترة (مفعّلة)'), style: TextStyle(fontWeight: FontWeight.w700, color: _filters.isEmpty ? p.textMuted : p.brandText)),
                          ),
                        ]),
                      ),
                      if (_showFilters) Padding(padding: const EdgeInsets.only(bottom: 12), child: _filterPanel(context)),
                      if (d.plans.isEmpty) GlassSurface(child: StateMessage(icon: LucideIcons.listFilter, title: context.t('لا توجد خطط تطابق الفلاتر.'))),
                      for (final (i, plan) in d.plans.indexed) Entrance(index: i.clamp(0, 5), child: Padding(padding: const EdgeInsets.only(bottom: 10), child: PlanCard(plan: plan, onTap: () => openPlan(context, plan.id)))),
                    ],
                  ],
          ),
        ),
      ),
    );
  }

  void _filter(PlanFilters f) {
    setState(() => _filters = f);
    _load();
  }

  /// The web page's filters: the card, the plan's status, its length.
  Widget _filterPanel(BuildContext context) {
    final f = _filters;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_cards.length > 1) ...[
          ChoiceGroup(label: context.t('البطاقة'), children: [
            ChoicePill(label: context.t('كل البطاقات'), selected: f.cardId == null, onTap: () => _filter(PlanFilters(status: f.status, minCount: f.minCount, maxCount: f.maxCount))),
            for (final c in _cards.entries) ChoicePill(label: c.value, selected: f.cardId == c.key, onTap: () => _filter(PlanFilters(cardId: c.key, status: f.status, minCount: f.minCount, maxCount: f.maxCount))),
          ]),
          const SizedBox(height: 14),
        ],
        ChoiceGroup(label: context.t('الحالة'), children: [
          for (final (v, l) in _statusFilters) ChoicePill(label: context.t(l), selected: f.status == v, onTap: () => _filter(PlanFilters(cardId: f.cardId, status: v, minCount: f.minCount, maxCount: f.maxCount))),
        ]),
        const SizedBox(height: 14),
        ChoiceGroup(label: context.t('المدة'), children: [
          for (final (min, max, l) in _durationFilters) ChoicePill(label: context.t(l), selected: f.minCount == min && f.maxCount == max, onTap: () => _filter(PlanFilters(cardId: f.cardId, status: f.status, minCount: min, maxCount: max))),
        ]),
      ]),
    );
  }

  TextStyle _figStyle(MallyPalette p) => TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text);

  Widget _fig(BuildContext context, String label, Widget value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t(label), style: TextStyle(fontSize: 11.5, color: context.palette.textMuted)),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: value),
      ]);
}

const planStatusLabels = {'active': 'نشطة', 'settled': 'مسددة', 'cancelled': 'ملغاة'};

class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.plan, required this.onTap});

  final InstallmentPlan plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pl = plan;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(icon: LucideIcons.calendarClock, background: p.brandSoft, foreground: p.brandText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pl.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                Text('${pl.cardName} · ${context.t('{0} من {1} أقساط', [pl.installmentsPaid, pl.count])}', style: TextStyle(fontSize: 12, color: p.textMuted)),
              ]),
            ),
            if (!pl.isActive) DotBadge(label: context.t(planStatusLabels[pl.status] ?? pl.status), background: p.neutralSoft, foreground: p.textMuted),
          ]),
          const SizedBox(height: 12),
          UsageBar(fraction: pl.totalPayable.isZero ? 0 : pl.paidTotal.shareOf(pl.totalPayable), color: p.brandText, height: 6, semanticLabel: context.t('ما تم سداده')),
          const SizedBox(height: 8),
          Row(children: [
            Text('${context.t('المتبقي')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
            MoneyText(pl.remaining, currency: pl.currency, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
            const Spacer(),
            if (pl.next != null) ...[
              Text('${context.t('القادم')} ${context.shortDate(pl.next!.dueDate)} · ', style: TextStyle(fontSize: 12, color: p.textMuted)),
              MoneyText(pl.next!.amount, currency: pl.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
            ],
          ]),
          if (pl.overdue.isPositive) Padding(padding: const EdgeInsets.only(top: 8), child: DotBadge(label: context.t('متأخر'), background: p.expenseSoft, foreground: p.expense)),
        ]),
      ),
    );
  }
}
