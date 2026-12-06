import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/smart/smart_repositories.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../account/plan_screen.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../wealth/kit.dart';

Money _m(Json j, String k) => Money.parse(j.text(k, '0'));

/// «المناسبات الكبرى» (web LifeEventsPage, Pro): a wedding, a home, a car, a
/// trip — the cost (with inflation), what is set aside, what is left and the
/// monthly saving it needs, its items and plans (cash, installments,
/// postponing). Nothing touches a wallet unless you confirm a real transaction.
class LifeEventsScreen extends StatelessWidget {
  const LifeEventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.lifeEvents;
    return PlanningScaffold(
      title: context.t('المناسبات الكبرى'),
      actions: [IconButton(tooltip: context.t('مناسبة جديدة'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const LifeEventFormScreen()))],
      body: ServerView<Json>(
        load: repo.overview,
        builder: (context, o, _) {
          final p = context.palette;
          final events = o.list('events');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            for (final t in o.list('totals'))
              StatGrid(children: [
                StatTile(label: context.t('التكلفة المتوقعة'), hint: context.t('{0} مناسبة', [t.intOr('events')]), child: SignedMoney(_m(t, 'projectedCost'), currency: t.text('currency', 'EGP'))),
                StatTile(label: context.t('المُغطّى'), child: SignedMoney(_m(t, 'covered'), currency: t.text('currency', 'EGP'))),
                StatTile(label: context.t('المتبقي'), child: SignedMoney(_m(t, 'remaining'), currency: t.text('currency', 'EGP'))),
                StatTile(label: context.t('المطلوب شهرياً'), child: SignedMoney(_m(t, 'requiredMonthly'), currency: t.text('currency', 'EGP'))),
              ]),
            if (events.isEmpty)
              EmptyCard(
                icon: LucideIcons.partyPopper,
                title: context.t('خطط لمناسبة كبيرة'),
                text: context.t('زواج، شقة، سيارة، سفر — اعرف تكلفتها مع التضخم وكم تدخر كل شهر لتصل في موعدها.'),
                action: PrimaryButton(label: context.t('مناسبة جديدة'), icon: LucideIcons.plus, onPressed: () => openForm(context, const LifeEventFormScreen())),
              )
            else ...[
              const SizedBox(height: 10),
              for (final e in events) ...[_EventCard(e: e), const SizedBox(height: 10)],
            ],
            if (o.list('upcoming').isNotEmpty) ...[
              PageHeading(context.t('مدفوعات قادمة')),
              FigureCard(children: [
                for (final u in o.list('upcoming')) FigureRow(label: '${u.text('name')} · ${u.text('eventName')}', hint: context.longDate(parseDay(u.text('date'))), value: SignedMoney(_m(u, 'amount'), currency: u.text('currency', 'EGP'), style: TextStyle(color: u.flag('overdue') ? p.expense : null))),
              ]),
            ],
            FootNote(context.t('التقديرات من بياناتك ونسبة التضخم التي تحددها — ليست وعداً. لا يتغير أي رصيد إلا إذا أكدت إنشاء عملية فعلية.')),
          ]);
        },
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.e});

  final Json e;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = e.objOr('figures');
    final cur = e.text('currency', 'EGP');
    final pct = double.tryParse(f.text('percent', '0')) ?? 0;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => pushPage(context, LifeEventScreen(id: e.intOr('id'))),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(e.text('name'), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            ToneBadge(label: context.t(lifeStatusLabels[e.text('status')] ?? e.text('status')), tone: switch (e.text('status')) { 'completed' => Tone.good, 'paused' => Tone.warn, 'cancelled' => Tone.neutral, _ => Tone.brand }),
          ]),
          Text('${context.t(lifeTemplateLabels[e.text('template')] ?? '')} · ${context.longDate(parseDay(e.text('targetDate')))}', style: TextStyle(fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 8),
          UsageBar(fraction: (pct / 100).clamp(0, 1), color: f.flag('reached') ? p.income : p.brandText),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(context.t('مُغطّى {0} من {1}', [moneyLabel(context, _m(f, 'covered'), currency: cur), moneyLabel(context, _m(f, 'projectedCost'), currency: cur)]), style: TextStyle(fontSize: 12, color: p.textMuted))),
            Text('${f.text('percent', '0')}%', style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
          ]),
          if (f['requiredMonthly'] != null && !f.flag('reached'))
            Text(context.t('تحتاج {0} شهرياً · {1}', [moneyLabel(context, _m(f, 'requiredMonthly'), currency: cur), context.t(f['onTrack'] == false ? 'متأخر عن الخطة' : f['onTrack'] == true ? 'على المسار' : 'لا يوجد ادخار منتظم بعد')]), style: TextStyle(fontSize: 12, color: f['onTrack'] == false ? p.warning : p.textFaint)),
        ]),
      ),
    );
  }
}

class LifeEventScreen extends StatelessWidget {
  const LifeEventScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.lifeEvents;
    return PlanningScaffold(
      title: context.t('المناسبة'),
      body: ServerView<Json>(load: () => repo.event(id), builder: (context, e, _) => _EventBody(e: e)),
    );
  }
}

class _EventBody extends StatelessWidget {
  const _EventBody({required this.e});

  final Json e;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.lifeEvents;
    final f = e.objOr('figures');
    final cur = e.text('currency', 'EGP');
    final id = e.intOr('id');
    final status = e.text('status');
    final items = e.list('items');
    final plans = e.list('plans');
    final history = e.list('history');
    Money mm(String k) => _m(f, k);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(e.text('name'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
            PopupMenuButton<String>(
              tooltip: context.t('إجراءات'),
              onSelected: (v) async {
                if (v == 'edit') return openForm(context, LifeEventFormScreen(event: e));
                if (v == 'delete') {
                  if (!await confirmAction(context, title: context.t('حذف المناسبة'), message: context.t('تُحذف المناسبة وبنودها وخططها وسجلها. العمليات الفعلية التي أنشأتها تبقى في محافظك.'), confirmLabel: context.t('حذف'))) return;
                  if (context.mounted && await runAction(context, () => repo.deleteEvent(id), 'تم الحذف') && context.mounted) Navigator.of(context).pop();
                  return;
                }
                if (context.mounted) await runAction(context, () => repo.action(id, v), 'تم الحفظ');
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                for (final a in lifeActionsByStatus[status] ?? const <String>[]) PopupMenuItem(value: a, child: Text(context.t(lifeActionLabels[a]!))),
                PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
              ],
            ),
          ]),
          Text('${context.t(lifeTemplateLabels[e.text('template')] ?? '')} · ${context.longDate(parseDay(e.text('targetDate')))} · ${context.t(lifePriorityLabels[e.text('priority')] ?? '')}', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
          const SizedBox(height: 10),
          UsageBar(fraction: ((double.tryParse(f.text('percent', '0')) ?? 0) / 100).clamp(0, 1), color: f.flag('reached') ? p.income : p.brandText),
          const SizedBox(height: 4),
          Text(context.t('{0}% · باقي {1} شهر', [f.text('percent', '0'), f.intOr('monthsLeft')]), style: TextStyle(fontSize: 12, color: p.textFaint)),
        ]),
      ),
      const SizedBox(height: 10),
      StatGrid(children: [
        StatTile(label: context.t('التكلفة المخططة'), child: SignedMoney(mm('plannedCost'), currency: cur)),
        StatTile(label: context.t('التكلفة المتوقعة'), hint: context.t('أثر التضخم {0}', [moneyLabel(context, mm('inflationImpact'), currency: cur)]), child: SignedMoney(mm('projectedCost'), currency: cur)),
        StatTile(label: context.t('المُدّخر لها'), hint: context.t('في اليد {0}', [moneyLabel(context, mm('onHand'), currency: cur)]), child: SignedMoney(mm('setAside'), currency: cur)),
        StatTile(label: context.t('المدفوع'), child: SignedMoney(mm('paid'), currency: cur)),
        StatTile(label: context.t('المتبقي'), child: SignedMoney(mm('remaining'), currency: cur)),
        if (f['requiredMonthly'] != null) StatTile(label: context.t('المطلوب شهرياً'), hint: f['averageMonthly'] == null ? null : context.t('متوسط ادخارك {0}', [moneyLabel(context, mm('averageMonthly'), currency: cur)]), child: SignedMoney(mm('requiredMonthly'), currency: cur)),
      ]),
      if (f['projectedDate'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('بمعدل ادخارك الحالي تصل في {0}', [context.longDate(parseDay(f.text('projectedDate')))]), style: TextStyle(fontSize: 12.5, color: f['onTrack'] == false ? p.warning : p.textMuted))),
      if (status == 'active' || status == 'paused') ...[
        const SizedBox(height: 12),
        Row(children: [
          for (final k in ['contribution', 'payment', 'withdrawal'])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: OutlinedButton(onPressed: () => openForm(context, LifeEntryFormScreen(event: e, kind: k)), child: Text(context.t(lifeEntryLabels[k]!), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
              ),
            ),
        ]),
      ],
      PageHeading(context.t('البنود'), action: TextButton.icon(onPressed: () => openForm(context, LifeItemFormScreen(eventId: id)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('بند')))),
      if (items.isEmpty)
        Text(context.t('أضف بنود المناسبة (القاعة، الأثاث…) لتعرف تكلفة كل جزء.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final it in items)
            InkWell(
              onTap: () => openForm(context, LifeItemFormScreen(eventId: id, item: it)),
              child: FigureRow(
                label: it.text('name'),
                hint: [context.t(lifeItemPriorityLabels[it.text('priority')] ?? ''), context.t(lifePaymentMethodLabels[it.text('paymentMethod')] ?? ''), if (it['dueDate'] != null) context.longDate(parseDay(it.text('dueDate')))].join(' · '),
                value: SignedMoney(_m(it, 'plannedAmount'), currency: cur),
              ),
            ),
        ]),
      PageHeading(context.t('الخطط'), action: TextButton.icon(onPressed: () => openForm(context, LifePlanFormScreen(event: e)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('خطة')))),
      if (plans.isEmpty)
        Text(context.t('قارن بين الشراء النقدي والتقسيط والتأجيل.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        for (final pl in plans) ...[_PlanCard(event: e, plan: pl), const SizedBox(height: 8)],
      PageHeading(context.t('السجل')),
      if (history.isEmpty)
        Text(context.t('لا توجد حركات بعد'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final h in history)
            FigureRow(
              label: context.t(lifeEntryLabels[h.text('kind')] ?? h.text('kind')),
              hint: [context.longDate(parseDay(h.text('date'))), if (h['itemName'] != null) h.text('itemName'), if (h['walletName'] != null) h.text('walletName'), if (h['notes'] != null) h.text('notes')].join(' · '),
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                SignedMoney(h.text('kind') == 'contribution' ? _m(h, 'amount') : -_m(h, 'amount'), signed: true, currency: cur),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.t('حذف'),
                  icon: Icon(LucideIcons.trash2, size: 15, color: p.textMuted),
                  onPressed: () async {
                    if (!await confirmAction(context, title: context.t('حذف الحركة'), message: context.t('تُحذف من سجل المناسبة. إن أنشأت عملية فعلية معها فهي تبقى في محفظتك.'), confirmLabel: context.t('حذف'))) return;
                    if (context.mounted) await runAction(context, () => repo.deleteEntry(id, h.intOr('id')), 'تم الحذف');
                  },
                ),
              ]),
            ),
        ]),
    ]);
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.event, required this.plan});

  final Json event;
  final Json plan;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.lifeEvents;
    final s = plan.objOr('simulation');
    final cur = event.text('currency', 'EGP');
    final id = event.intOr('id');
    final planId = plan.intOr('id');
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(plan.text('name'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
          if (plan.flag('active')) ToneBadge(label: context.t('الخطة المعتمدة'), tone: Tone.good),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'activate') await runAction(context, () => repo.activatePlan(id, planId), 'تم اعتماد الخطة');
              if (v == 'edit' && context.mounted) await openForm(context, LifePlanFormScreen(event: event, plan: plan));
              if (v == 'delete' && context.mounted) await runAction(context, () => repo.deletePlan(id, planId), 'تم الحذف');
            },
            itemBuilder: (_) => [
              if (!plan.flag('active')) PopupMenuItem(value: 'activate', child: Text(context.t('اعتماد الخطة'))),
              PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
              PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
            ],
          ),
        ]),
        Text(context.t(lifeStrategyLabels[plan.text('strategy')] ?? plan.text('strategy')), style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 6),
        KeyValue(context.t('التكلفة الإجمالية'), SignedMoney(_m(s, 'totalCost'), currency: cur)),
        if (_m(s, 'financingCost').isPositive) KeyValue(context.t('تكلفة التمويل'), SignedMoney(_m(s, 'financingCost'), currency: cur)),
        KeyValue(context.t('المتاح بحلول الموعد'), SignedMoney(_m(s, 'fundsByTarget'), currency: cur)),
        if (_m(s, 'shortfall').isPositive) KeyValue(context.t('العجز'), SignedMoney(-_m(s, 'shortfall'), currency: cur)),
        if (_m(s, 'surplus').isPositive) KeyValue(context.t('الفائض'), SignedMoney(_m(s, 'surplus'), currency: cur)),
        if (s['extraMonthlyNeeded'] != null) KeyValue(context.t('ادخار إضافي شهرياً'), SignedMoney(_m(s, 'extraMonthlyNeeded'), currency: cur)),
        if (s['monthlyAfterTarget'] != null) KeyValue(context.t('قسط شهري بعد الموعد'), SignedMoney(_m(s, 'monthlyAfterTarget'), currency: cur)),
        Text(context.t(s.flag('feasible') ? 'الخطة ممكنة بمواردك المسجلة' : 'الخطة تحتاج موارد إضافية'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.flag('feasible') ? p.income : p.warning)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- forms

class LifeEventFormScreen extends StatefulWidget {
  const LifeEventFormScreen({super.key, this.event});

  final Json? event;

  @override
  State<LifeEventFormScreen> createState() => _LifeEventFormScreenState();
}

class _LifeEventFormScreenState extends State<LifeEventFormScreen> with FormStateKit {
  late final Json? _e = widget.event;
  late final _name = TextEditingController(text: _e?.text('name') ?? '');
  late final _description = TextEditingController(text: _e?.str('description') ?? '');
  late final _target = TextEditingController(text: _e == null ? '' : plainAmount(_m(_e, 'targetAmount')));
  late final _initial = TextEditingController(text: _e == null ? '' : plainAmount(_m(_e, 'initialAmount')));
  late final _inflation = TextEditingController(text: _e?.text('inflationRate', '0') ?? '0');
  late String _template = _e?.text('template') ?? 'marriage';
  late String _priority = _e?.text('priority') ?? 'medium';
  late DateTime _date = _e == null ? DateTime(today().year + 1, today().month, 1) : parseDay(_e.text('targetDate'));
  late int? _wallet = _e?.intOrNull('walletId');
  bool _withItems = true;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context).catchError((_) => <Wallet>[]);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _target, _initial, _inflation]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_e == null ? 'مناسبة جديدة' : 'تعديل المناسبة'),
        saveLabel: context.t(_e == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
            if (!amountOk(_target.text)) 'targetAmount': 'أدخل مبلغاً صحيحاً',
            if (_initial.text.trim().isNotEmpty && !amountOk(_initial.text, allowZero: true)) 'initialAmount': 'أدخل مبلغاً صحيحاً',
          })) {
            return;
          }
          final items = _e == null && _withItems ? lifeTemplateItems[_template] ?? const <String>[] : const <String>[];
          final body = {
            'name': _name.text.trim(),
            'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
            'template': _template,
            'mode': _e?.text('mode') ?? (items.isEmpty ? 'simple' : 'advanced'),
            'targetAmount': _target.text.trim(),
            'currency': _e?.text('currency', 'EGP') ?? 'EGP',
            'targetDate': isoDay(_date),
            'initialAmount': _initial.text.trim().isEmpty ? '0' : _initial.text.trim(),
            'walletId': _wallet,
            'priority': _priority,
            'inflationRate': _inflation.text.trim().isEmpty ? '0' : _inflation.text.trim(),
            if (_e == null) 'items': [for (final i in items) {'name': context.t(i), 'plannedAmount': '1.00', 'priority': 'important', 'paymentMethod': 'cash'}],
          };
          submit(() => Repos.of(context).parity.lifeEvents.saveEvent(_e?.intOr('id'), body), _e == null ? 'تمت إضافة المناسبة' : 'تم الحفظ');
        },
        children: [
          if (_e == null)
            ChoiceGroup(label: context.t('نوع المناسبة'), children: [
              for (final t in lifeTemplateLabels.entries) ChoicePill(label: context.t(t.value), selected: _template == t.key, onTap: () => setState(() => (_template = t.key, dirty = true))),
            ]),
          FormSection(child: MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 120, error: err('name'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('التكلفة المستهدفة (بأسعار اليوم)'), controller: _target, error: err('targetAmount'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('الموعد المستهدف'), value: _date, error: err('targetDate'), onChanged: (d) => setState(() => (_date = d, dirty = true)))),
          FormSection(child: MoneyField(label: context.t('ما ادخرته لها حتى الآن (اختياري)'), controller: _initial, error: err('initialAmount'), onChanged: (_) => touch())),
          FormSection(child: WalletChoice(label: context.t('محفظة الادخار (اختياري)'), wallets: _wallets, value: _wallet, noneLabel: 'بدون محفظة', onChanged: (v) => setState(() => (_wallet = v, dirty = true)))),
          FormSection(
            child: ChoiceGroup(label: context.t('الأولوية'), children: [
              for (final pr in lifePriorityLabels.entries) ChoicePill(label: context.t(pr.value), selected: _priority == pr.key, onTap: () => setState(() => (_priority = pr.key, dirty = true))),
            ]),
          ),
          FormSection(child: MallyTextField(label: context.t('التضخم السنوي المتوقع %'), controller: _inflation, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('inflationRate'), onChanged: (_) => touch())),
          if (_e == null && (lifeTemplateItems[_template] ?? const []).isNotEmpty)
            FormSection(
              child: GlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: ToggleRow(title: context.t('أضف البنود المعتادة'), subtitle: (lifeTemplateItems[_template] ?? const []).map((i) => context.t(i)).join('، '), value: _withItems, onChanged: (v) => setState(() => _withItems = v)),
              ),
            ),
          FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLines: 2, maxLength: 1000, onChanged: (_) => touch())),
          if (_e == null && _withItems) FormSection(child: Notice(text: context.t('البنود تُضاف بمبلغ رمزي؛ عدّل مبلغ كل بند من صفحة المناسبة.'))),
        ],
      );
}

class LifeItemFormScreen extends StatefulWidget {
  const LifeItemFormScreen({super.key, required this.eventId, this.item});

  final int eventId;
  final Json? item;

  @override
  State<LifeItemFormScreen> createState() => _LifeItemFormScreenState();
}

class _LifeItemFormScreenState extends State<LifeItemFormScreen> with FormStateKit {
  late final Json? _i = widget.item;
  late final _name = TextEditingController(text: _i?.text('name') ?? '');
  late final _amount = TextEditingController(text: _i == null ? '' : plainAmount(_m(_i, 'plannedAmount')));
  late final _notes = TextEditingController(text: _i?.str('notes') ?? '');
  late String _priority = _i?.text('priority') ?? 'important';
  late String _method = _i?.text('paymentMethod') ?? 'cash';
  late DateTime? _due = _i?['dueDate'] == null ? null : parseDay(_i!.text('dueDate'));

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.lifeEvents;
    return FormPage(
      title: context.t(_i == null ? 'بند جديد' : 'تعديل البند'),
      saveLabel: context.t(_i == null ? 'إضافة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      actions: [
        if (_i != null)
          IconButton(
            tooltip: context.t('حذف'),
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              if (!await confirmAction(context, title: context.t('حذف البند'), message: _i.text('name'), confirmLabel: context.t('حذف'))) return;
              if (context.mounted && await runAction(context, () => repo.deleteItem(widget.eventId, _i.intOr('id')), 'تم الحذف') && context.mounted) Navigator.of(context).pop();
            },
          ),
      ],
      onSave: () {
        if (invalid({if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب', if (!amountOk(_amount.text)) 'plannedAmount': 'أدخل مبلغاً صحيحاً'})) return;
        submit(
          () => repo.saveItem(widget.eventId, _i?.intOr('id'), {
            'name': _name.text.trim(),
            'plannedAmount': _amount.text.trim(),
            'priority': _priority,
            'dueDate': _due == null ? null : isoDay(_due!),
            'paymentMethod': _method,
            'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          }),
          'تم الحفظ',
        );
      },
      children: [
        MallyTextField(label: context.t('البند'), controller: _name, maxLength: 120, error: err('name'), onChanged: (_) => touch()),
        FormSection(child: MoneyField(label: context.t('المبلغ المخطط'), controller: _amount, error: err('plannedAmount'), onChanged: (_) => touch())),
        FormSection(
          child: ChoiceGroup(label: context.t('الأهمية'), children: [
            for (final pr in lifeItemPriorityLabels.entries) ChoicePill(label: context.t(pr.value), selected: _priority == pr.key, onTap: () => setState(() => (_priority = pr.key, dirty = true))),
          ]),
        ),
        FormSection(
          child: ChoiceGroup(label: context.t('طريقة الدفع المتوقعة'), children: [
            for (final m in lifePaymentMethodLabels.entries) ChoicePill(label: context.t(m.value), selected: _method == m.key, onTap: () => setState(() => (_method = m.key, dirty = true))),
          ]),
        ),
        FormSection(child: OptionalDateChoice(label: context.t('موعد الدفع (اختياري)'), value: _due, onChanged: (d) => setState(() => (_due = d, dirty = true)))),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, onChanged: (_) => touch())),
      ],
    );
  }
}

class LifePlanFormScreen extends StatefulWidget {
  const LifePlanFormScreen({super.key, required this.event, this.plan});

  final Json event;
  final Json? plan;

  @override
  State<LifePlanFormScreen> createState() => _LifePlanFormScreenState();
}

class _LifePlanFormScreenState extends State<LifePlanFormScreen> with FormStateKit {
  late final Json? _pl = widget.plan;
  late final _name = TextEditingController(text: _pl?.text('name') ?? '');
  late String _strategy = _pl?.text('strategy') ?? 'cash';
  late final _down = TextEditingController(text: _pl == null ? '' : plainAmount(_m(_pl, 'downPayment')));
  late final _months = TextEditingController(text: _pl?['installmentMonths']?.toString() ?? '');
  late final _postpone = TextEditingController(text: _pl?['postponeMonths']?.toString() ?? '');
  late final _rate = TextEditingController(text: _pl?.text('financingRate', '0') ?? '0');
  late final List<Map<String, Object?>> _sources = [
    for (final s in (_pl?.list('sources') ?? const <Json>[])) {for (final k in const ['kind', 'label', 'amount', 'currency', 'rate', 'frequency', 'startDate', 'months']) k: s[k]},
  ];

  Future<void> _editSource([int? index]) async {
    final r = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => FundingSourceFormScreen(eventCurrency: widget.event.text('currency', 'EGP'), source: index == null ? null : _sources[index])),
    );
    if (r == null || !mounted) return;
    setState(() {
      if (index == null) {
        _sources.add(r);
      } else {
        _sources[index] = r;
      }
      dirty = true;
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _down, _months, _postpone, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_pl == null ? 'خطة جديدة' : 'تعديل الخطة'),
        saveLabel: context.t(_pl == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
            if (_strategy == 'installment' && int.tryParse(_months.text.trim()) == null) 'installmentMonths': 'أدخل عدد شهور التقسيط',
            if (_strategy == 'postpone' && int.tryParse(_postpone.text.trim()) == null) 'postponeMonths': 'أدخل عدد شهور التأجيل',
          })) {
            return;
          }
          submit(
            () => Repos.of(context).parity.lifeEvents.savePlan(widget.event.intOr('id'), _pl?.intOr('id'), {
              'name': _name.text.trim(),
              'strategy': _strategy,
              'postponeMonths': _strategy == 'postpone' ? int.tryParse(_postpone.text.trim()) : null,
              'downPayment': _strategy == 'installment' && _down.text.trim().isNotEmpty ? _down.text.trim() : '0',
              'installmentMonths': _strategy == 'installment' ? int.tryParse(_months.text.trim()) : null,
              'financingRate': _strategy == 'installment' && _rate.text.trim().isNotEmpty ? _rate.text.trim() : '0',
              'sources': _sources,
            }),
            'تم الحفظ',
          );
        },
        children: [
          MallyTextField(label: context.t('اسم الخطة'), controller: _name, maxLength: 120, error: err('name'), onChanged: (_) => touch()),
          FormSection(
            child: ChoiceGroup(label: context.t('الاستراتيجية'), children: [
              for (final s in lifeStrategyLabels.entries) ChoicePill(label: context.t(s.value), selected: _strategy == s.key, onTap: () => setState(() => (_strategy = s.key, dirty = true))),
            ]),
          ),
          if (_strategy == 'installment') ...[
            FormSection(child: MoneyField(label: context.t('المقدم'), controller: _down, error: err('downPayment'), onChanged: (_) => touch())),
            FormSection(child: MallyTextField(label: context.t('عدد شهور التقسيط'), controller: _months, ltr: true, keyboardType: TextInputType.number, error: err('installmentMonths'), onChanged: (_) => touch())),
            FormSection(child: MallyTextField(label: context.t('نسبة التمويل السنوية %'), controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('financingRate'), onChanged: (_) => touch())),
          ],
          if (_strategy == 'postpone') FormSection(child: MallyTextField(label: context.t('التأجيل (شهور)'), controller: _postpone, ltr: true, keyboardType: TextInputType.number, error: err('postponeMonths'), onChanged: (_) => touch())),
          FormSection(child: Text(context.t('مصادر التمويل'), style: const TextStyle(fontWeight: FontWeight.w800))),
          for (var i = 0; i < _sources.length; i++)
            FormSection(
              child: GlassSurface(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                child: Row(children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _editSource(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${_sources[i]['label'] ?? context.t(fundingKindLabels[_sources[i]['kind']] ?? '${_sources[i]['kind']}')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            '${_sources[i]['amount']} ${_sources[i]['currency']} · ${context.t(_sources[i]['frequency'] == 'monthly' ? 'شهرياً' : 'مرة واحدة')} · ${context.longDate(parseDay('${_sources[i]['startDate']}'))}${_sources[i]['months'] != null ? ' · ${context.t('{0} شهر', [_sources[i]['months']!])}' : ''}',
                            style: TextStyle(fontSize: 12, color: context.palette.textMuted),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  IconButton(tooltip: context.t('حذف'), icon: const Icon(LucideIcons.trash2, size: 18), onPressed: () => setState(() => (_sources.removeAt(i), dirty = true))),
                ]),
              ),
            ),
          if (_sources.length < 20) FormSection(child: Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: _editSource, icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('إضافة مصدر'))))),
          if (err('sources') != null) Text(err('sources')!, style: TextStyle(fontSize: 12, color: context.palette.expense)),
          FormSection(child: Notice(text: context.t('النتيجة محاكاة من أرقامك المسجلة ومصادرك المتوقعة؛ لا يتحرك أي رصيد.'))),
        ],
      );
}

class LifeEntryFormScreen extends StatefulWidget {
  const LifeEntryFormScreen({super.key, required this.event, required this.kind});

  final Json event;
  final String kind;

  @override
  State<LifeEntryFormScreen> createState() => _LifeEntryFormScreenState();
}

class _LifeEntryFormScreenState extends State<LifeEntryFormScreen> with FormStateKit {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = today();
  int? _item;
  bool _fromSavings = true;
  bool _createTransaction = false;
  bool _confirm = false;
  int? _wallet;
  int? _category;
  List<Wallet>? _wallets;
  List<({int id, String name})> _categories = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      final w = await movableWallets(context).catchError((_) => <Wallet>[]);
      List<({int id, String name})> cats = const [];
      try {
        final f = await repos.transactions.fetchFilterOptions();
        cats = [for (final c in f.categories) (id: c.id, name: c.name)];
      } catch (_) {}
      if (mounted) setState(() => (_wallets = w, _categories = cats));
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _txHint => switch (widget.kind) {
        'contribution' => 'يُسجَّل تحويل من المحفظة المختارة إلى محفظة ادخار المناسبة.',
        'withdrawal' => 'يُسجَّل تحويل من محفظة ادخار المناسبة إلى المحفظة المختارة.',
        _ => 'يُسجَّل مصروف من المحفظة المختارة تحت التصنيف المختار.',
      };

  @override
  Widget build(BuildContext context) {
    final items = widget.event.list('items');
    final kind = widget.kind;
    return FormPage(
      title: context.t(lifeEntryLabels[kind]!),
      saveLabel: context.t('تسجيل'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({
          if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً',
          if (_createTransaction && _wallet == null) 'walletId': 'اختر المحفظة',
          if (_createTransaction && kind == 'payment' && _category == null) 'categoryId': 'اختر التصنيف',
          if (_createTransaction && !_confirm) 'confirm': 'أكّد إنشاء العملية الفعلية أولاً',
        })) {
          return;
        }
        submit(
          () => Repos.of(context).parity.lifeEvents.addEntry(widget.event.intOr('id'), {
            'kind': kind,
            'amount': _amount.text.trim(),
            'date': isoDay(_date),
            'itemId': kind == 'payment' ? _item : null,
            'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            'fromSavings': _fromSavings,
            'createTransaction': _createTransaction,
            'confirm': _confirm,
            'walletId': _createTransaction ? _wallet : null,
            'categoryId': _createTransaction && kind == 'payment' ? _category : null,
          }),
          'تم التسجيل',
        );
      },
      children: [
        MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch()),
        FormSection(child: PickDate(label: context.t('التاريخ'), value: _date, onChanged: (d) => setState(() => _date = d))),
        if (kind == 'payment' && items.isNotEmpty)
          FormSection(
            child: ChoiceGroup(label: context.t('البند (اختياري)'), children: [
              ChoicePill(label: context.t('بدون'), selected: _item == null, onTap: () => setState(() => _item = null)),
              for (final i in items) ChoicePill(label: i.text('name'), selected: _item == i.intOr('id'), onTap: () => setState(() => _item = i.intOr('id'))),
            ]),
          ),
        if (kind == 'payment')
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(title: context.t('مدفوعة من مدخر المناسبة'), value: _fromSavings, onChanged: (v) => setState(() => _fromSavings = v)),
            ),
          ),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(title: context.t('إنشاء العملية الفعلية في المحافظ'), subtitle: context.t(_txHint), value: _createTransaction, onChanged: (v) => setState(() => (_createTransaction = v, _confirm = false))),
          ),
        ),
        if (_createTransaction) ...[
          FormSection(child: WalletChoice(label: context.t('المحفظة'), wallets: _wallets, value: _wallet, error: err('walletId'), onChanged: (v) => setState(() => _wallet = v))),
          if (kind == 'payment')
            FormSection(
              child: ChoiceGroup(label: context.t('التصنيف'), error: err('categoryId'), children: [
                for (final c in _categories) ChoicePill(label: c.name, selected: _category == c.id, onTap: () => setState(() => _category = c.id)),
              ]),
            ),
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(icon: LucideIcons.shieldCheck, title: context.t('أؤكد إنشاء العملية الفعلية'), subtitle: err('confirm'), value: _confirm, onChanged: (v) => setState(() => _confirm = v)),
            ),
          ),
        ] else
          FormSection(child: Notice(text: context.t('بدون عملية فعلية: يُسجَّل المبلغ في المناسبة فقط ولا يتغير أي رصيد.'))),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, onChanged: (_) => touch())),
      ],
    );
  }
}

/// Life events need Pro: the server says so; this opens the plan page.
void openPlanFromLifeEvents(BuildContext context) => pushPage(context, const PlanScreen());

const fundingKindLabels = {
  'monthly_income': 'جزء من الدخل الشهري',
  'existing_savings': 'مدخرات موجودة',
  'association': 'قبض جمعية',
  'bonus': 'مكافأة أو حافز',
  'asset_sale': 'بيع أصل',
  'installment': 'تمويل بالتقسيط',
  'other': 'مصدر آخر',
};

/// One expected funding source of a plan (an assumption: no wallet moves). Returns the source to the plan form.
class FundingSourceFormScreen extends StatefulWidget {
  const FundingSourceFormScreen({super.key, required this.eventCurrency, this.source});

  final String eventCurrency;
  final Map<String, Object?>? source;

  @override
  State<FundingSourceFormScreen> createState() => _FundingSourceFormScreenState();
}

class _FundingSourceFormScreenState extends State<FundingSourceFormScreen> with FormStateKit {
  late final Map<String, Object?> _s = widget.source ?? const {};
  late String _kind = '${_s['kind'] ?? 'monthly_income'}';
  late final _label = TextEditingController(text: '${_s['label'] ?? ''}');
  late final _amount = TextEditingController(text: _s['amount'] == null ? '' : plainAmount(Money.parse('${_s['amount']}')));
  late final _currency = TextEditingController(text: '${_s['currency'] ?? widget.eventCurrency}');
  late final _rate = TextEditingController(text: '${_s['rate'] ?? ''}');
  late String _frequency = '${_s['frequency'] ?? 'monthly'}';
  late DateTime _start = _s['startDate'] == null ? today() : parseDay('${_s['startDate']}');
  late final _months = TextEditingController(text: '${_s['months'] ?? ''}');

  @override
  void dispose() {
    for (final c in [_label, _amount, _currency, _rate, _months]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _foreign => _currency.text.trim().toUpperCase() != widget.eventCurrency.toUpperCase();

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(widget.source == null ? 'مصدر تمويل' : 'تعديل المصدر'),
        saveLabel: context.t('تم'),
        phase: phase,
        dirty: dirty,
        formError: null,
        onSave: () {
          final months = int.tryParse(_months.text.trim());
          if (invalid({
            if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً',
            if (!RegExp(r'^[A-Za-z]{3}$').hasMatch(_currency.text.trim())) 'currency': 'رمز العملة من 3 حروف',
            if (_foreign && !decimalOk(_rate.text, decimals: 6)) 'rate': 'أدخل سعر الصرف: كم يساوي 1 من عملة المصدر بعملة المناسبة',
            if (_frequency == 'monthly' && _months.text.trim().isNotEmpty && (months == null || months < 1 || months > 120)) 'months': 'من 1 إلى 120 شهراً',
          })) {
            return;
          }
          Navigator.of(context).pop(<String, Object?>{
            'kind': _kind,
            'label': _label.text.trim().isEmpty ? null : _label.text.trim(),
            'amount': _amount.text.trim(),
            'currency': _currency.text.trim().toUpperCase(),
            'rate': _foreign ? _rate.text.trim() : null,
            'frequency': _frequency,
            'startDate': isoDay(_start),
            'months': _frequency == 'monthly' ? months : null,
          });
        },
        children: [
          ChoiceGroup(label: context.t('النوع'), children: [
            for (final k in fundingKindLabels.entries) ChoicePill(label: context.t(k.value), selected: _kind == k.key, onTap: () => setState(() => (_kind = k.key, dirty = true))),
          ]),
          FormSection(child: MallyTextField(label: context.t('الاسم (اختياري)'), controller: _label, maxLength: 120, onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('التكرار'), children: [
              ChoicePill(label: context.t('شهرياً'), selected: _frequency == 'monthly', onTap: () => setState(() => (_frequency = 'monthly', dirty = true))),
              ChoicePill(label: context.t('مرة واحدة'), selected: _frequency == 'once', onTap: () => setState(() => (_frequency = 'once', dirty = true))),
            ]),
          ),
          FormSection(child: MoneyField(label: context.t(_frequency == 'monthly' ? 'المبلغ كل شهر' : 'المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('العملة'), controller: _currency, ltr: true, maxLength: 3, error: err('currency'), onChanged: (_) => setState(() => dirty = true))),
          if (_foreign) FormSection(child: MallyTextField(label: context.t('سعر الصرف: 1 {0} = ? {1}', [_currency.text.trim().toUpperCase(), widget.eventCurrency]), controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('rate'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t(_frequency == 'monthly' ? 'أول شهر' : 'تاريخ توفر المبلغ'), value: _start, onChanged: (d) => setState(() => (_start = d, dirty = true)))),
          if (_frequency == 'monthly') FormSection(child: MallyTextField(label: context.t('عدد الشهور (فارغ: حتى موعد المناسبة)'), controller: _months, ltr: true, keyboardType: TextInputType.number, error: err('months'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('افتراض للتخطيط فقط: لا يُسجَّل دخل ولا يتحرك أي رصيد.'))),
        ],
      );
}
