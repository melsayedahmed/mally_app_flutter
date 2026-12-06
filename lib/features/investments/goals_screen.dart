import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/investments_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../wealth/kit.dart';

const _stateLabels = {'active': 'نشط', 'completed': 'تحقق', 'archived': 'مؤرشف'};

/// «الأهداف الاستثمارية» (web InvestmentGoalsPage): a target for a portfolio's value, several portfolios
/// together, realized profit or dividend income — progress measured by the server from your records.
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الأهداف الاستثمارية'),
      actions: [IconButton(tooltip: context.t('هدف جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const GoalFormScreen()))],
      body: ServerView<List<InvestmentGoal>>(
        load: repos.investments.goals,
        builder: (context, goals, _) {
          if (goals.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              EmptyCard(
                icon: LucideIcons.target,
                title: context.t('لا توجد أهداف بعد'),
                text: context.t('حدد مبلغاً تريد الوصول إليه — قيمة محفظة أو أرباحاً محققة أو دخل توزيعات — وتابع تقدمك والمتبقي.'),
                action: PrimaryButton(label: context.t('هدف جديد'), icon: LucideIcons.plus, onPressed: () => openForm(context, const GoalFormScreen())),
              ),
            ]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            for (final g in goals) ...[_GoalCard(g: g), const SizedBox(height: 10)],
            FootNote(context.t('التقدم يُقاس من بياناتك المسجلة فقط (الأسعار التي سجلتها، المبيعات والتوزيعات الفعلية) — ليس توقعاً ولا وعداً بعائد.')),
          ]);
        },
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.g});

  final InvestmentGoal g;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              Text(context.t(goalTypeLabels[g.goalType] ?? g.goalType), style: TextStyle(fontSize: 12, color: p.textMuted)),
            ]),
          ),
          ToneBadge(label: context.t(_stateLabels[g.state] ?? g.state), tone: g.state == 'completed' ? Tone.good : g.state == 'archived' ? Tone.neutral : Tone.brand),
          PopupMenuButton<String>(
            tooltip: context.t('إجراءات'),
            onSelected: (v) async {
              if (v == 'edit') return openForm(context, GoalFormScreen(goal: g));
              if (v == 'delete') {
                if (await confirmAction(context, title: context.t('حذف الهدف'), message: context.t('يُحذف الهدف فقط؛ لا تتغير أي بيانات.'), confirmLabel: context.t('حذف')) && context.mounted) {
                  await runAction(context, () => repos.investments.deleteGoal(g.id), 'تم الحذف');
                }
                return;
              }
              if (context.mounted) await runAction(context, () => repos.investments.goalAction(g.id, v), 'تم الحفظ');
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
              if (g.reached && g.status != 'locked') PopupMenuItem(value: 'lock', child: Text(context.t('تأكيد تحقيق الهدف'))),
              if (g.status == 'locked') PopupMenuItem(value: 'unlock', child: Text(context.t('إلغاء التأكيد'))),
              PopupMenuItem(value: g.status == 'archived' ? 'restore' : 'archive', child: Text(context.t(g.status == 'archived' ? 'استعادة' : 'أرشفة'))),
              PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
            ],
          ),
        ]),
        const SizedBox(height: 10),
        UsageBar(fraction: (g.bar / 100).clamp(0, 1), color: g.reached ? p.income : p.brandText, semanticLabel: '${g.name} ${percentText(g.percent)}'),
        const SizedBox(height: 8),
        KeyValue(context.t('الحالي'), g.current == null ? Text(context.t('غير متاح')) : SignedMoney(g.current!)),
        KeyValue(context.t('المستهدف'), SignedMoney(g.target)),
        KeyValue(context.t('المتبقي'), g.remaining == null ? const Text('—') : SignedMoney(g.remaining!)),
        KeyValue(context.t('نسبة الإنجاز'), Text(percentText(g.percent))),
        if (g.targetDate != null) KeyValue(context.t('التاريخ المستهدف'), Text(context.longDate(g.targetDate!))),
        if (g.portfolios.isNotEmpty) KeyValue(context.t('المحافظ'), Text(g.portfolios.map((x) => x.name).join('، '))),
        const SizedBox(height: 6),
        Text(context.t(g.basis), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
        for (final c in g.caveats) Text('• ${context.t(c)}', style: TextStyle(fontSize: 11.5, color: p.warning)),
      ]),
    );
  }
}

class GoalFormScreen extends StatefulWidget {
  const GoalFormScreen({super.key, this.goal});

  final InvestmentGoal? goal;

  @override
  State<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends State<GoalFormScreen> with FormStateKit {
  late final InvestmentGoal? _g = widget.goal;
  late final _name = TextEditingController(text: _g?.name ?? '');
  late final _target = TextEditingController(text: _g == null ? '' : plainAmount(_g.target));
  late String _type = _g?.goalType ?? 'portfolio_value';
  late String _period = _g?.dividendPeriod ?? 'trailing_12m';
  late DateTime? _targetDate = _g?.targetDate;
  late DateTime? _startDate = _g?.startDate;
  late final Set<int> _portfolios = {...?_g?.portfolios.map((x) => x.id)};
  List<PortfolioSummary>? _all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final o = await Repos.of(context).investments.overview();
        if (mounted) setState(() => _all = o.portfolios);
      } catch (_) {
        if (mounted) setState(() => _all = const []);
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  bool get _needsStart => _type == 'realized_profit' || (_type == 'dividend_income' && _period == 'since_start');

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_g == null ? 'هدف جديد' : 'تعديل الهدف'),
        saveLabel: context.t(_g == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final found = {
            if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
            if (!amountOk(_target.text)) 'targetAmount': 'أدخل مبلغاً صحيحاً',
            if (_type == 'portfolio_value' && _portfolios.length != 1) 'portfolioIds': 'اختر المحفظة التي يقاس بها الهدف',
            if (_type == 'dividend_income' && _period == 'since_start' && _startDate == null) 'startDate': 'حدد تاريخ البدء',
          };
          if (invalid(found)) return;
          submit(
            () => Repos.of(context).investments.saveGoal(_g?.id, {
              'name': _name.text.trim(),
              'goalType': _type,
              'targetAmount': _target.text.trim(),
              'targetDate': _targetDate == null ? null : isoDay(_targetDate!),
              'startDate': _needsStart && _startDate != null ? isoDay(_startDate!) : null,
              'dividendPeriod': _type == 'dividend_income' ? _period : null,
              'portfolioIds': _portfolios.toList(),
            }),
            _g == null ? 'تمت إضافة الهدف' : 'تم حفظ الهدف',
          );
        },
        children: [
          MallyTextField(label: context.t('اسم الهدف'), controller: _name, maxLength: 80, error: err('name'), onChanged: (_) => touch()),
          FormSection(
            child: ChoiceGroup(label: context.t('نوع الهدف'), children: [
              for (final t in goalTypes) ChoicePill(label: context.t(goalTypeLabels[t]!), selected: _type == t, onTap: () => setState(() => _type = t)),
            ]),
          ),
          FormSection(child: MoneyField(label: context.t('المبلغ المستهدف'), controller: _target, error: err('targetAmount'), onChanged: (_) => touch())),
          if (_type == 'dividend_income')
            FormSection(
              child: ChoiceGroup(label: context.t('فترة حساب التوزيعات'), children: [
                for (final d in dividendPeriods) ChoicePill(label: context.t(dividendPeriodLabels[d]!), selected: _period == d, onTap: () => setState(() => _period = d)),
              ]),
            ),
          if (_needsStart) FormSection(child: OptionalDateChoice(label: context.t('يُحسب من تاريخ'), value: _startDate, error: err('startDate'), onChanged: (d) => setState(() => _startDate = d))),
          FormSection(child: OptionalDateChoice(label: context.t('التاريخ المستهدف (اختياري)'), value: _targetDate, error: err('targetDate'), onChanged: (d) => setState(() => _targetDate = d))),
          FormSection(
            child: _all == null
                ? Text(context.t('جارٍ التحميل…'))
                : ChoiceGroup(label: context.t(_type == 'portfolio_value' ? 'المحفظة' : 'المحافظ (بدون اختيار = كل المحافظ)'), error: err('portfolioIds'), children: [
                    for (final pf in _all!)
                      ChoicePill(
                        label: pf.name,
                        selected: _portfolios.contains(pf.id),
                        onTap: () => setState(() {
                          if (_type == 'portfolio_value') {
                            _portfolios
                              ..clear()
                              ..add(pf.id);
                          } else if (!_portfolios.remove(pf.id)) {
                            _portfolios.add(pf.id);
                          }
                        }),
                      ),
                  ]),
          ),
        ],
      );
}
