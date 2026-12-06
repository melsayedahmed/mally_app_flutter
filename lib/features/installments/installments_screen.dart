import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/installments/installments_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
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

class _InstallmentsScreenState extends State<InstallmentsScreen> {
  InstallmentsOverview? _data;
  String? _error;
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
      final d = await _repos.installments.overview();
      if (mounted) setState(() => _data = d);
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
                    if (d.plans.isEmpty)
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
                                    Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: u.status == 'overdue' ? p.expenseSoft : p.neutralSoft, shape: BoxShape.circle), child: Text('${u.number}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: u.status == 'overdue' ? p.expense : p.textMuted))),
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
                      Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(context.t('الخطط'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                      for (final (i, plan) in d.plans.indexed) Entrance(index: i.clamp(0, 5), child: Padding(padding: const EdgeInsets.only(bottom: 10), child: PlanCard(plan: plan, onTap: () => openPlan(context, plan.id)))),
                    ],
                  ],
          ),
        ),
      ),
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
