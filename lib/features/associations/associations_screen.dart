import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/associations/associations_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'association_detail_screen.dart';
import 'association_forms.dart';

Future<void> openAssociation(BuildContext context, int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AssociationDetailScreen(id: id)));

const frequencyLabels = {'monthly': 'شهري', 'semimonthly': 'مرتين شهرياً', 'biweekly': 'كل أسبوعين', 'weekly': 'أسبوعي'};

/// «الجمعيات» (web AssociationsPage on a phone): what you still pay and
/// still collect, then each association with its progress and next step.
class AssociationsScreen extends StatefulWidget {
  const AssociationsScreen({super.key});

  @override
  State<AssociationsScreen> createState() => _AssociationsScreenState();
}

class _AssociationsScreenState extends State<AssociationsScreen> {
  List<Association>? _items;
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
      final list = await _repos.associations.list();
      if (mounted) setState(() => _items = list);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final m = await openAssociationForm(context);
    if (m != null && mounted) showDone(context, context.t(m));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = _items;
    var toPay = Money.zero;
    var toCollect = Money.zero;
    for (final a in items ?? const <Association>[]) {
      if (!a.isActive) continue;
      toPay = toPay + a.remainingAmount;
      toCollect = toCollect + a.remainingToReceive;
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(context.t('الجمعيات'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [IconButton(tooltip: context.t('إضافة جمعية'), onPressed: _add, icon: Icon(LucideIcons.plus, color: p.brandText))],
      ),
      body: AmbientBackground(
        child: RefreshIndicator(
          onRefresh: _load,
          color: p.brandText,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: items == null
                ? [
                    if (_error != null)
                      GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))
                    else
                      const Shimmer(child: Column(children: [SkeletonBox(height: 110, radius: 24), SizedBox(height: 14), SkeletonBox(height: 120, radius: 18)])),
                  ]
                : [
                    if (items.isEmpty)
                      GlassSurface(child: StateMessage(icon: LucideIcons.users, tone: StateTone.brand, title: context.t('لا توجد جمعيات'), description: context.t('سجّل جمعيتك لتتابع الأقساط ودورك في القبض.'), actionLabel: context.t('إضافة جمعية'), onAction: _add))
                    else ...[
                      Entrance(
                        index: 0,
                        child: HeroSurface(
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(context.t('باقي عليك دفعه'), style: TextStyle(fontSize: 13, color: p.textMuted)),
                                FittedBox(fit: BoxFit.scaleDown, child: AnimatedMoneyText(toPay, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.textStrong))),
                              ]),
                            ),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(context.t('باقي لك تقبضه'), style: TextStyle(fontSize: 13, color: p.textMuted)),
                                FittedBox(fit: BoxFit.scaleDown, child: AnimatedMoneyText(toCollect, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.income))),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final (i, a) in items.indexed) Entrance(index: 1 + i.clamp(0, 5), child: Padding(padding: const EdgeInsets.only(bottom: 10), child: AssociationCard(association: a, onTap: () => openAssociation(context, a.id)))),
                    ],
                  ],
          ),
        ),
      ),
    );
  }
}

class AssociationCard extends StatelessWidget {
  const AssociationCard({super.key, required this.association, required this.onTap});

  final Association association;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = association;
    final action = a.action;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(icon: LucideIcons.users, background: p.brandSoft, foreground: p.brandText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                Text('${context.t(frequencyLabels[a.frequency] ?? a.frequency)} · ${context.t('{0} حصة', [a.shares])} · ${context.t('القسط {0} من {1}', [a.currentInstallment, a.installmentsCount])}', style: TextStyle(fontSize: 12, color: p.textMuted)),
              ]),
            ),
            if (a.installmentsBehind > 0) DotBadge(label: context.t('{0} متأخر', [a.installmentsBehind]), background: p.expenseSoft, foreground: p.expense),
          ]),
          const SizedBox(height: 12),
          UsageBar(fraction: (double.tryParse(a.progressPercent) ?? 0) / 100, color: p.brandText, height: 6, semanticLabel: context.t('التقدم')),
          const SizedBox(height: 8),
          Row(children: [
            Text('${context.t('القسط')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
            MoneyText(a.installmentAmount, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
            const Spacer(),
            if (action?.kind == 'collect' && action!.amount != null) ...[
              Icon(LucideIcons.gift, size: 14, color: p.income),
              const SizedBox(width: 4),
              Text('${context.t('دورك للقبض')} ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.income)),
              MoneyText(action.amount!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.income)),
            ] else if (a.next != null) ...[
              Text('${context.t('القادم')} ${context.shortDate(a.next!.dueDate)}', style: TextStyle(fontSize: 12, color: p.textMuted)),
            ],
          ]),
        ]),
      ),
    );
  }
}
