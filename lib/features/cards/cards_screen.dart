import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/cards/cards_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/entrance.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'card_detail_screen.dart';
import '../wealth/kit.dart' show moneyLabel;
import 'card_face.dart';
import 'card_forms.dart';

Future<void> openCard(BuildContext context, int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CardDetailScreen(id: id)));

/// «بطاقات الائتمان» (web CreditCardsPage on a phone): what is owed and
/// available per currency, the next dues across cards, then each card with its
/// utilisation. The card is a liability: never added to the wallets' money.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  CardsOverview? _data;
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
      final d = await _repos.cards.overview();
      if (mounted) setState(() => _data = d);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final message = await openCardForm(context);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = _data;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(context.t('بطاقات الائتمان'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [IconButton(tooltip: context.t('إضافة بطاقة'), onPressed: _add, icon: Icon(LucideIcons.plus, color: p.brandText))],
      ),
      body: AmbientBackground(
        child: RefreshIndicator(
          onRefresh: _load,
          color: p.brandText,
          child: d == null
              ? ListView(padding: const EdgeInsets.all(16), children: [
                  if (_error != null)
                    GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))
                  else
                    const Shimmer(child: Column(children: [SkeletonBox(height: 130, radius: 24), SizedBox(height: 14), SkeletonBox(height: 150, radius: 22)])),
                ])
              : EntranceScope(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      if (d.cards.isEmpty)
                        GlassSurface(child: StateMessage(icon: LucideIcons.creditCard, tone: StateTone.brand, title: context.t('لا توجد بطاقات'), description: context.t('أضف بطاقتك لتتابع المستحق والمتاح ومواعيد السداد.'), actionLabel: context.t('إضافة بطاقة'), onAction: _add))
                      else ...[
                        for (final t in d.totals)
                          Entrance(
                            index: 0,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: HeroSurface(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(context.t('المستحق على البطاقات'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted)),
                                  FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: AnimatedMoneyText(t.outstanding, currency: t.currency, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: p.cardDebt))),
                                  const SizedBox(height: 10),
                                  Row(children: [
                                    Expanded(child: _fig(context, 'المتاح', t.available, t.currency)),
                                    Expanded(child: _fig(context, 'الحد', t.limit, t.currency)),
                                    Expanded(child: _fig(context, 'متأخر', t.overdue, t.currency, danger: t.overdue.isPositive)),
                                  ]),
                                ]),
                              ),
                            ),
                          ),
                        if (d.calendar.isNotEmpty) ...[
                          Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 8), child: Text(context.t('المواعيد القادمة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                          Entrance(
                            index: 1,
                            child: GlassSurface(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(children: [
                                for (final c in d.calendar.take(5))
                                  Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      child: Row(children: [
                                        Icon(LucideIcons.calendarClock, size: 18, color: c.daysUntil < 0 ? p.expense : p.textMuted),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Text(c.cardName, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                                            Text('${context.longDate(c.dueDate)} · ${c.daysUntil < 0 ? context.t('متأخر') : context.t('بعد {0} يوم', [c.daysUntil])}', style: TextStyle(fontSize: 12, color: c.daysUntil <= 3 ? p.warning : p.textMuted)),
                                          ]),
                                        ),
                                        MoneyText(c.remaining, currency: c.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                                      ]),
                                    ),
                              ]),
                            ),
                          ),
                        ],
                        Padding(padding: const EdgeInsets.fromLTRB(4, 18, 4, 8), child: Text(context.t('بطاقاتك'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                        for (final (i, c) in d.cards.indexed) Entrance(index: 2 + i.clamp(0, 4), child: Padding(padding: const EdgeInsets.only(bottom: 12), child: CardTile(card: c, onTap: () => openCard(context, c.id)))),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _fig(BuildContext context, String label, Money amount, String currency, {bool danger = false}) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.t(label), style: TextStyle(fontSize: 12, color: p.textMuted)),
      FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(amount, currency: currency, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: danger ? p.expense : p.text))),
    ]);
  }
}

const _cardStatus = {
  'clear': ('لا مستحقات', 'good'),
  'upcoming': ('مستحقات قادمة', 'neutral'),
  'due_soon': ('سداد قريب', 'warn'),
  'due_today': ('مستحق اليوم', 'brand'),
  'overdue': ('سداد متأخر', 'bad'),
};

/// A card as on the web's cards page: its face in its own colour, its status and
/// repayment rule, what is owed and what is available, utilisation, the next payment.
class CardTile extends StatelessWidget {
  const CardTile({super.key, required this.card, required this.onTap, this.showFigures = true});

  final CreditCard card;
  final VoidCallback onTap;
  final bool showFigures;

  static CardFaceData faceOf(CreditCard c) => CardFaceData(
        name: c.name,
        nickname: c.nickname,
        issuer: c.issuer,
        network: c.network,
        lastFour: c.lastFour,
        color: c.color,
        accentColor: c.accentColor,
        numberDisplay: c.numberDisplay,
        status: c.status,
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = card;
    final f = c.figures;
    final util = double.tryParse(f.utilizationPercent) ?? 0;
    final barColor = util >= 95 ? MallyColors.rose500 : (util >= 70 ? MallyColors.amber500 : MallyColors.brand500);
    final status = _cardStatus[f.status] ?? ('', 'neutral');
    final (badgeBg, badgeFg) = switch (c.isActive ? status.$2 : 'neutral') {
      'good' => (p.incomeSoft, p.income),
      'warn' => (p.warningSoft, p.warning),
      'bad' => (p.expenseSoft, p.expense),
      'brand' => (p.brandSoft, p.brandText),
      _ => (p.neutralSoft, p.textMuted),
    };
    final face = Pressable(onTap: onTap, scale: 0.985, child: CardFace(card: faceOf(c), compact: true));
    if (!showFigures) return face;
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        face,
        const SizedBox(height: 14),
        Row(children: [
          DotBadge(label: context.t(c.isActive ? status.$1 : (c.status == 'archived' ? 'مؤرشفة' : 'موقوفة مؤقتاً')), background: badgeBg, foreground: badgeFg),
          const Spacer(),
          Text(
            c.repaymentMode == 'statement' ? context.t('كشف يوم {0}', [c.statementClosingDay ?? '—']) : context.t('السداد بعد {0} يوماً', [c.repaymentDays ?? '—']),
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('المستحق (دين)'), style: TextStyle(fontSize: 12, color: p.textMuted)),
              FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(f.outstanding, currency: c.currency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('المتاح للاستخدام'), style: TextStyle(fontSize: 12, color: p.textMuted)),
              FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(f.available, currency: c.currency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.income))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(context.t('نسبة الاستخدام'), style: TextStyle(fontSize: 12, color: p.textMuted))),
          Flexible(child: Text(context.t('{0}% من {1}', [f.utilizationPercent, moneyLabel(context, c.creditLimit, currency: c.currency)]), textAlign: TextAlign.end, style: TextStyle(fontSize: 12, color: p.textMuted))),
        ]),
        const SizedBox(height: 5),
        UsageBar(fraction: (util / 100).clamp(0, 1).toDouble(), color: barColor, height: 8, semanticLabel: context.t('نسبة الاستخدام')),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (f.nextDue != null)
              Row(children: [
                Text('${context.t('السداد القادم')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
                Text(context.shortDate(f.nextDue!.date), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
                const Spacer(),
                MoneyText(f.nextDue!.amount, currency: c.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
              ])
            else
              Text(context.t('لا مستحقات قادمة'), style: TextStyle(fontSize: 12, color: p.textMuted)),
            if (f.overdue.isPositive)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Text(context.t('متأخر'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.expense)),
                  const Spacer(),
                  MoneyText(f.overdue, currency: c.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.expense)),
                ]),
              ),
            if (f.scheduledInstallments.isPositive)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Text(context.t('منها أقساط مستقبلية'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const Spacer(),
                  MoneyText(f.scheduledInstallments, currency: c.currency, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
