import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart' show WriteFailure;
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../invest_pro/invest_more_screens.dart' show RightsScreen;
import '../payday/payday_forms.dart' show OptionalDateChoice;
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, moneyLabel, runAction;
import 'extras_kit.dart';

// «الإجراءات المؤسسية» (web /investments/actions): bonus shares, splits and reverse splits,
// rights issues and spin-offs as in the company's announcement, with the cash dividends
// recorded on the portfolio pages — each with its terms, its effect on the holding (the
// server's replay) and its history. Nothing is assumed: the terms are what you enter.

const actionKinds = {'bonus': 'أسهم مجانية', 'split': 'تجزئة / تجميع أسهم', 'rights': 'حق اكتتاب (زيادة رأس مال)', 'spinoff': 'انقسام / توزيع عيني', 'cash_dividend': 'توزيع نقدي'};
const actionStates = {
  'announced': 'معلن — لم يُطبَّق',
  'applied': 'مُطبَّق',
  'cost_pending': 'مُطبَّق — التكلفة معلّقة',
  'available': 'متاح للاكتتاب',
  'subscribed': 'تم الاكتتاب',
  'partially_subscribed': 'اكتتاب جزئي',
  'expired': 'انتهت المدة',
  'rights_sold': 'بيعت الحقوق',
  'cancelled': 'ملغى',
  'expected': 'متوقع (تقديرك)',
  'eligible': 'مستحق',
  'paid': 'مدفوع',
};
const _groups = [('all', 'الكل'), ('pending', 'قيد الانتظار'), ('completed', 'مكتمل'), ('partial', 'مكتمل جزئياً'), ('cancelled', 'ملغى')];
const _fractions = {'round_down': 'تُقرَّب لأسفل (لا تُسلَّم ولا يُدفع مقابلها)', 'cash_in_lieu': 'يُدفع مقابلها نقداً', 'keep': 'تُسلَّم كسور أسهم (حتى 4 منازل)'};
const _verifications = {'unverified': 'غير متحقق منه', 'user_verified': 'تحققت منه من الإفصاح الرسمي', 'provider_verified': 'من مزود بيانات موثق'};

Tone _stateTone(String s) => switch (s) {
      'applied' || 'subscribed' || 'paid' => Tone.good,
      'cost_pending' || 'partially_subscribed' || 'eligible' => Tone.warn,
      'cancelled' || 'expired' || 'rights_sold' => Tone.neutral,
      _ => Tone.brand,
    };

class CorporateActionsScreen extends StatefulWidget {
  const CorporateActionsScreen({super.key});

  @override
  State<CorporateActionsScreen> createState() => _CorporateActionsScreenState();
}

class _CorporateActionsScreenState extends State<CorporateActionsScreen> {
  int? _portfolio;
  String _kind = 'all';
  String _group = 'all';

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('الإجراءات المؤسسية'),
      actions: [IconButton(tooltip: context.t('إجراء جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => openExtraForm(context, const CorporateActionFormScreen()))],
      body: ServerView<Json>(
        reloadKey: Object.hash(_portfolio, _kind, _group),
        load: () => repo.corporateActions({if (_portfolio != null) 'portfolioId': _portfolio, if (_kind != 'all') 'kind': _kind, if (_group != 'all') 'group': _group}),
        builder: (context, v, _) {
          final p = context.palette;
          final rows = [for (final r in (v['rows'] as List? ?? const [])) r as Json];
          final portfolios = [for (final e in (v['portfolios'] as List? ?? const [])) e as Json];
          Widget pills<T>(List<(T, String)> options, T value, ValueChanged<T> on) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (val, l) in options) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoicePill(label: l, selected: value == val, onTap: () => on(val))),
                ]),
              );
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              context.t('سجّل الأسهم المجانية والتجزئة وحقوق الاكتتاب والانقسامات كما في إفصاح الشركة. التوزيعات النقدية تظهر هنا من قسم التوزيعات.'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            if (portfolios.length > 1) ...[
              pills<int?>([(null, context.t('كل المحافظ')), for (final pf in portfolios) (pf.intOr('id'), pf.text('name'))], _portfolio, (v) => setState(() => _portfolio = v)),
              const SizedBox(height: 8),
            ],
            pills<String>([('all', context.t('كل الأنواع')), for (final e in actionKinds.entries) (e.key, context.t(e.value))], _kind, (v) => setState(() => _kind = v)),
            const SizedBox(height: 8),
            pills<String>([for (final (k, l) in _groups) (k, context.t(l))], _group, (v) => setState(() => _group = v)),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              EmptyCard(icon: LucideIcons.split, title: context.t('لا توجد إجراءات مؤسسية'))
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.divider),
                    _ActionRow(row: rows[i]),
                  ],
                ]),
              ),
            const SizedBox(height: 10),
            Text(
              context.t('الشروط (النسب والتواريخ ومعالجة الكسور) كما تدخلها من إفصاح الشركة؛ لا نفترض قواعد البورصة أو الضرائب أو شركة السمسرة. الأسهم المجانية والتجزئة لا تُعدّ ربحاً ولا دخلاً، والأسعار المسجلة قبلها لا تتغير — تُعدَّل للتقييم فقط.'),
              style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint),
            ),
          ]);
        },
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.row});

  final Json row;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final date = dayOf(row['date']);
    final dividend = row.text('kind') == 'cash_dividend';
    final symbol = row['symbol'] as String?;
    return InkWell(
      onTap: dividend ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CorporateActionScreen(id: row.intOr('id')))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${row.text('assetName')}${symbol == null ? '' : ' · $symbol'}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
              Text('${context.t(actionKinds[row.text('kind')] ?? row.text('kind'))} · ${row.text('terms')}', style: TextStyle(fontSize: 12, color: p.textMuted)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                ToneBadge(label: context.t(actionStates[row.text('state')] ?? row.text('state')), tone: _stateTone(row.text('state'))),
                if (date != null) Text(context.longDate(date), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                Text(row.text('portfolioName'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Text(row.text('impact'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong)),
        ]),
      ),
    );
  }
}

/// One action: its terms, what it did (or would do) to the holding, its state and history.
class CorporateActionScreen extends StatelessWidget {
  const CorporateActionScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return ServerView<Json>(
      load: () => repo.corporateAction(id),
      builder: (context, d, _) {
        final p = context.palette;
        final a = d.objOr('action');
        final state = d.text('state');
        final impact = d.objOr('impact');
        final result = impact['result'] is Map ? impact.objOr('result') : null;
        final rights = impact['rights'] is Map ? impact.objOr('rights') : null;
        final history = [for (final h in (d['history'] as List? ?? const [])) h as Json];
        final type = a.text('actionType');
        final status = a.text('status');
        String? day(String k) => dayOf(a[k]) == null ? null : context.longDate(dayOf(a[k])!);
        Future<void> reasonAction(String title, String label, Future<void> Function(String) call, String done) async {
          final reason = await askReason(context, title: context.t(title), message: context.t('يُحفظ مع السجل في سجل التعديلات.'), confirmLabel: context.t(label));
          if (reason == null || !context.mounted) return;
          await runAction(context, () => call(reason), done);
        }

        return PlanningScaffold(
          title: '${a.text('assetName')} · ${context.t(actionKinds[type] ?? type)}',
          body: ListView(padding: const EdgeInsets.all(16), children: [
            GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(a.text('portfolioName'), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
                  ToneBadge(label: context.t(actionStates[state] ?? state), tone: _stateTone(state)),
                ]),
                const SizedBox(height: 10),
                for (final (label, value) in [
                  (context.t('النسبة'), '${a.text('ratioNew')} : ${a.text('ratioBase')}'),
                  if (a['eligibleQuantity'] != null) (context.t('الأسهم المستحقة'), a.text('eligibleQuantity')),
                  if (day('announcementDate') != null) (context.t('تاريخ الإعلان'), day('announcementDate')!),
                  if (day('exDate') != null) (context.t('تاريخ الاستحقاق (Ex-date)'), day('exDate')!),
                  if (day('recordDate') != null) (context.t('تاريخ القيد'), day('recordDate')!),
                  if (day('effectiveDate') != null) (context.t('تاريخ التنفيذ'), day('effectiveDate')!),
                  if (type != 'rights') (context.t('الكسور'), context.t(_fractions[a.text('fractionTreatment')] ?? a.text('fractionTreatment'))),
                  if (type == 'spinoff') (context.t('الأصل الموزَّع'), a.text('targetAssetName', '—')),
                  if (type == 'spinoff') (context.t('نسبة التكلفة المنقولة (%)'), a['allocationPercent'] == null ? context.t('معلّقة') : '${a.text('allocationPercent')}%'),
                  if (type == 'rights' && a['subscriptionPrice'] != null) (context.t('سعر الاكتتاب'), a.text('subscriptionPrice')),
                  if (type == 'rights' && day('subscriptionEnd') != null) (context.t('نهاية الاكتتاب'), day('subscriptionEnd')!),
                  (context.t('التحقق'), context.t(_verifications[a.text('verification')] ?? a.text('verification'))),
                  if (a['sourceReference'] != null) (context.t('المصدر (رابط أو رقم الإفصاح)'), a.text('sourceReference')),
                  if (a['notes'] != null) (context.t('ملاحظات'), a.text('notes')),
                  if (a['cancelReason'] != null) (context.t('السبب'), a.text('cancelReason')),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 130, child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textMuted))),
                      Expanded(child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            _ImpactCard(impact: impact, result: result, rights: rights, applied: status == 'applied'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (status == 'announced' && type != 'rights')
                FilledButton.tonalIcon(icon: const Icon(LucideIcons.check, size: 16), label: Text(context.t('تطبيق على الرصيد')), onPressed: () => runAction(context, () => repo.applyCorporateAction(id), 'تم تطبيق الإجراء على الرصيد')),
              if (status == 'applied')
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.undo2, size: 16),
                  label: Text(context.t('إلغاء التطبيق')),
                  onPressed: () => reasonAction('إلغاء التطبيق', 'إلغاء التطبيق', (r) => repo.unapplyCorporateAction(id, r), 'أُلغي التطبيق؛ الإجراء معلن فقط'),
                ),
              if (type == 'spinoff' && status == 'applied')
                OutlinedButton.icon(icon: const Icon(LucideIcons.percent, size: 16), label: Text(context.t(a['allocationPercent'] == null ? 'تأكيد توزيع التكلفة' : 'تعديل توزيع التكلفة')), onPressed: () => _allocation(context, a)),
              if (type == 'rights')
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.ticket, size: 16),
                  label: Text(context.t('مركز الحقوق')),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RightsScreen())),
                ),
              if (status != 'cancelled')
                OutlinedButton.icon(
                  icon: Icon(LucideIcons.ban, size: 16, color: p.expense),
                  label: Text(context.t('إلغاء الإجراء'), style: TextStyle(color: p.expense)),
                  onPressed: () => reasonAction('إلغاء الإجراء؟', 'إلغاء الإجراء', (r) => repo.cancelCorporateAction(id, r), 'أُلغي الإجراء؛ لم يعد يؤثر على الرصيد'),
                ),
            ]),
            if (type == 'rights')
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('البيع والانتهاء والاكتتاب بطلب من «الاكتتابات»'), style: TextStyle(fontSize: 12, color: p.textMuted))),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(context.t('سجل التغييرات'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              const SizedBox(height: 6),
              Text(
                context.t('{0} تغيير محفوظ في سجل التعديلات، آخرها {1}', [history.length, DateTime.tryParse(history.first.text('changedAt')) == null ? '' : context.longDate(DateTime.parse(history.first.text('changedAt')).toLocal())]),
                style: TextStyle(fontSize: 12.5, color: p.textMuted),
              ),
            ],
          ]),
        );
      },
    );
  }

  Future<void> _allocation(BuildContext context, Json a) async {
    final c = TextEditingController(text: a['allocationPercent'] as String? ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(d.t('توزيع التكلفة على الأصل الموزَّع')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(d.t('النسبة من تكلفة السهم الأصلي التي تنتقل إلى الأصل الموزَّع، كما في إفصاح الشركة أو إرشادات جهة موثوقة. لا نفترض نسبة.'), style: const TextStyle(fontSize: 12.5, height: 1.5)),
          const SizedBox(height: 10),
          MallyTextField(label: d.t('النسبة المنقولة (%)'), controller: c, ltr: true, hint: d.t('بين 0 و100 (حتى 4 منازل).'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(d.t('إلغاء'))),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(d.t('حفظ'))),
        ],
      ),
    );
    c.dispose();
    if (v == null || v.isEmpty || !context.mounted) return;
    await runAction(context, () => Repos.of(context).parity.extras.setAllocation(id, v), 'تم حفظ توزيع التكلفة');
  }
}

/// What the action does to the holding (the server's replay): before and after, the shares delivered, the fraction.
class _ImpactCard extends StatelessWidget {
  const _ImpactCard({required this.impact, required this.result, required this.rights, required this.applied, this.title});

  final Json impact;
  final Json? result;
  final Json? rights;
  final bool applied;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = result;
    final rt = rights;
    final ent = dayOf(impact['entitlementDate']);
    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textMuted))),
            Text(value, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong)),
          ]),
        );
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title ?? context.t(applied ? 'الأثر على الرصيد' : 'الأثر المتوقع عند التطبيق'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 6),
        if (ent != null && impact['heldAtEntitlement'] != null) Text('${context.t('رصيدك في نهاية {0} (تاريخ الاستحقاق):', [context.longDate(ent)])} ${impact.text('heldAtEntitlement')}', style: TextStyle(fontSize: 12.5, color: p.text)),
        if (r != null) ...[
          const SizedBox(height: 6),
          line(context.t('قبل'), '${r.objOr('before').text('quantity')} ${context.t('سهم')}'),
          line(context.t('بعد'), '${r.objOr('after').text('quantity')} ${context.t('سهم')}'),
          line(context.t('المُسلَّم'), r.text('delivered')),
          if (Money.parse(r.text('fraction', '0')).isPositive) line(context.t('كسر غير مُسلَّم'), r.text('fraction')),
          if (Money.parse(r.text('cashInLieu', '0')).isPositive) line(context.t('المبلغ المدفوع عن الكسور'), moneyLabel(context, Money.parse(r.text('cashInLieu')))),
          if (r['costMoved'] != null) line(context.t('التكلفة المنقولة'), moneyLabel(context, Money.parse(r.text('costMoved')))),
          if (r.objOr('after')['averageCost'] != null) line(context.t('متوسط التكلفة للسهم'), r.objOr('after').text('averageCost')),
        ],
        if (rt != null) ...[
          const SizedBox(height: 6),
          line(context.t('الحق المحسوب'), rt.text('entitled')),
          if (Money.parse(rt.text('fraction', '0')).isPositive) line(context.t('كسر غير مستحق'), rt.text('fraction')),
          line(context.t('تكلفة الاكتتاب الكامل'), moneyLabel(context, Money.parse(rt.text('fullCost', '0')))),
          const SizedBox(height: 6),
          Text(context.t('الحق لا يضيف أسهماً ولا يخصم نقدية. الأسهم تُضاف فقط عند تسجيل الاكتتاب والدفع (عملية شراء بسعر الاكتتاب).'), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
        ],
        if (impact['priceFactor'] != null) ...[
          const SizedBox(height: 6),
          Text('${context.t('الأسعار المسجلة قبل هذا الإجراء تُضرب في')} ${impact.text('priceFactor')} ${context.t('عند التقييم فقط (لا تتغير السجلات)، حتى لا يظهر ربح أو خسارة وهمية من تغير عدد الأسهم.')}', style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint)),
        ],
        if (r == null && rt == null) Text(context.t('لم يحن بعد'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- the form

/// A new action (web CorporateActionForm): its type, the stock, the terms and dates as in the
/// company's announcement, with the server's preview of its effect before it is saved.
class CorporateActionFormScreen extends StatefulWidget {
  const CorporateActionFormScreen({super.key});

  @override
  State<CorporateActionFormScreen> createState() => _CorporateActionFormScreenState();
}

class _CorporateActionFormScreenState extends State<CorporateActionFormScreen> with FormSaving {
  String _type = 'bonus';
  int? _portfolio;
  int? _asset;
  int? _target;
  DateTime? _announcement;
  DateTime? _ex;
  DateTime? _record;
  DateTime? _effective;
  DateTime? _subStart;
  DateTime? _subEnd;
  String _fraction = 'round_down';
  String _verification = 'unverified';
  bool _apply = true;
  final _ratioNew = TextEditingController();
  final _ratioBase = TextEditingController();
  final _eligible = TextEditingController();
  final _price = TextEditingController();
  final _allocation = TextEditingController();
  final _cashInLieu = TextEditingController();
  final _source = TextEditingController();
  final _notes = TextEditingController();
  Json? _view;
  Json? _preview;
  String? _previewError;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final v = await Repos.of(context).parity.extras.corporateActions(const {});
      if (!mounted) return;
      final portfolios = [for (final e in (v['portfolios'] as List? ?? const [])) e as Json];
      setState(() {
        _view = v;
        _portfolio = portfolios.where((e) => !e.flag('archived')).firstOrNull?.intOr('id');
      });
    } on WriteFailure catch (e) {
      if (mounted) setState(() => formError = e.message);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_ratioNew, _ratioBase, _eligible, _price, _allocation, _cashInLieu, _source, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Json _body() => {
        'actionType': _type,
        'assetId': _asset,
        'announcementDate': _announcement == null ? null : isoDay(_announcement!),
        'exDate': _ex == null ? null : isoDay(_ex!),
        'recordDate': _record == null ? null : isoDay(_record!),
        'effectiveDate': _effective == null ? null : isoDay(_effective!),
        'ratioNew': _ratioNew.text.trim(),
        'ratioBase': _ratioBase.text.trim(),
        if (_type != 'split') 'eligibleQuantity': _eligible.text.trim(),
        'fractionTreatment': _type == 'rights' && _fraction == 'cash_in_lieu' ? 'round_down' : _fraction,
        if (_type != 'rights') 'cashInLieu': amountText(_cashInLieu.text),
        if (_type == 'rights') ...{
          'subscriptionPrice': _price.text.trim(),
          'subscriptionStart': _subStart == null ? null : isoDay(_subStart!),
          'subscriptionEnd': _subEnd == null ? null : isoDay(_subEnd!),
        },
        if (_type == 'spinoff') ...{'targetAssetId': _target, 'allocationPercent': _allocation.text.trim()},
        'source': 'manual',
        'sourceReference': _source.text.trim().isEmpty ? null : _source.text.trim(),
        'verification': _verification,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      };

  bool get _complete =>
      _asset != null &&
      _ratioNew.text.trim().isNotEmpty &&
      _ratioBase.text.trim().isNotEmpty &&
      (_type == 'split' || _eligible.text.trim().isNotEmpty) &&
      (_type == 'rights' ? _price.text.trim().isNotEmpty : _effective != null) &&
      (_type != 'spinoff' || _target != null);

  /// The server's preview, a moment after the terms stop changing.
  void _changed() {
    touch();
    _debounce?.cancel();
    if (!_complete) {
      setState(() {
        _preview = null;
        _previewError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        final pr = await Repos.of(context).parity.extras.previewCorporateAction(_body());
        if (mounted) {
          setState(() {
            _preview = pr;
            _previewError = pr['problem'] as String?;
          });
        }
      } on WriteFailure catch (e) {
        if (mounted) {
          setState(() {
            _preview = null;
            _previewError = e.fields.values.firstOrNull ?? e.message;
          });
        }
      }
    });
  }

  void _save() {
    final repo = Repos.of(context).parity.extras;
    final apply = _type != 'rights' && _apply;
    submit(
      () => repo.createCorporateAction(_body(), apply: apply),
      apply ? 'تم تسجيل الإجراء وتطبيقه على الرصيد' : 'تم تسجيل الإجراء',
      local: {
        if (_asset == null) 'assetId': 'اختر السهم',
        if (_ratioNew.text.trim().isEmpty) 'ratioNew': 'هذا الحقل مطلوب',
        if (_ratioBase.text.trim().isEmpty) 'ratioBase': 'هذا الحقل مطلوب',
        if (_type != 'split' && _eligible.text.trim().isEmpty) 'eligibleQuantity': 'هذا الحقل مطلوب',
        if (_type != 'rights' && _effective == null) 'effectiveDate': 'هذا الحقل مطلوب',
        if (_type == 'rights' && _price.text.trim().isEmpty) 'subscriptionPrice': 'هذا الحقل مطلوب',
        if (_type == 'spinoff' && _target == null) 'targetAssetId': 'اختر السهم أو الأصل الموزَّع (غير السهم الأصلي)',
      },
    );
  }

  Widget _number(TextEditingController c, String key, String label, {String? hint}) => FormSection(
        top: 12,
        child: MallyTextField(
          label: context.t(label),
          controller: c,
          ltr: true,
          hint: hint == null ? null : context.t(hint),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          error: err(key),
          onChanged: (_) => _changed(),
        ),
      );

  Widget _date(String key, String label, DateTime? value, ValueChanged<DateTime?> set) => FormSection(
        top: 12,
        child: OptionalDateChoice(label: context.t(label), value: value, error: err(key), onChanged: (d) {
          set(d);
          _changed();
        }),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = _view;
    final portfolios = [for (final e in (v?['portfolios'] as List? ?? const [])) e as Json];
    final assets = [for (final e in (v?['assets'] as List? ?? const [])) if ((e as Json).intOr('portfolioId') == _portfolio) e];
    final example = switch (_type) { 'bonus' => 'مثال: 1 مجاني لكل 5 أسهم', 'rights' => 'مثال: سهم اكتتاب لكل 4 أسهم', 'spinoff' => 'مثال: سهم من الشركة الجديدة لكل 2', _ => 'تجزئة 1→5: قبل 1، بعد 5 · تجميع 5→1: قبل 5، بعد 1' };
    final future = _effective != null && _effective!.isAfter(DateTime.now());
    return FormPage(
      title: context.t('إجراء مؤسسي جديد'),
      saveLabel: context.t(_type != 'rights' && _apply ? 'حفظ وتطبيق' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: v == null ? null : _save,
      children: [
        Text(context.t('أدخل الشروط كما في إفصاح الشركة الرسمي. تظهر المعاينة قبل الحفظ.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(
          child: ChoiceGroup(label: context.t('نوع الإجراء'), children: [
            for (final k in const ['bonus', 'split', 'rights', 'spinoff']) ChoicePill(label: context.t(actionKinds[k]!), selected: _type == k, onTap: () {
                  setState(() => _type = k);
                  _changed();
                }),
          ]),
        ),
        if (v == null)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else ...[
          if (portfolios.length > 1)
            FormSection(
              child: ChoiceGroup(label: context.t('المحفظة'), children: [
                for (final pf in portfolios)
                  if (!pf.flag('archived'))
                    ChoicePill(label: pf.text('name'), selected: _portfolio == pf.intOr('id'), onTap: () => setState(() {
                          _portfolio = pf.intOr('id');
                          _asset = null;
                          _target = null;
                        })),
              ]),
            ),
          FormSection(
            child: assets.isEmpty
                ? Text(context.t('أضفه أولاً كسهم في نفس المحفظة إن لم يكن موجوداً.'), style: TextStyle(color: p.textMuted))
                : ChoiceGroup(label: context.t(_type == 'spinoff' ? 'السهم الأصلي' : 'السهم'), error: err('assetId'), children: [
                    for (final a in assets) ChoicePill(label: a['symbol'] == null ? a.text('name') : '${a.text('name')} · ${a.text('symbol')}', selected: _asset == a.intOr('id'), onTap: () {
                  setState(() => _asset = a.intOr('id'));
                  _changed();
                }),
                  ]),
          ),
          if (_type == 'spinoff' && assets.isNotEmpty)
            FormSection(
              child: ChoiceGroup(label: context.t('السهم أو الأصل الموزَّع'), error: err('targetAssetId'), children: [
                for (final a in assets)
                  if (a.intOr('id') != _asset) ChoicePill(label: a.text('name'), selected: _target == a.intOr('id'), onTap: () {
                  setState(() => _target = a.intOr('id'));
                  _changed();
                }),
              ]),
            ),
          FormSection(label: context.t('النسبة'), child: Text(context.t(example), style: TextStyle(fontSize: 12, color: p.textFaint))),
          _number(_ratioNew, 'ratioNew', _type == 'split' ? 'عدد الأسهم بعد' : (_type == 'bonus' ? 'أسهم مجانية' : (_type == 'rights' ? 'أسهم اكتتاب' : 'أسهم موزعة'))),
          _number(_ratioBase, 'ratioBase', _type == 'split' ? 'عدد الأسهم قبل' : 'لكل أسهم مستحقة'),
          if (_type != 'split') _number(_eligible, 'eligibleQuantity', 'الأسهم المستحقة', hint: 'رصيدك في نهاية اليوم السابق لتاريخ الاستحقاق (أو تاريخ القيد).'),
          _date('announcementDate', 'تاريخ الإعلان', _announcement, (d) => _announcement = d),
          _date('exDate', 'تاريخ الاستحقاق (Ex-date)', _ex, (d) => _ex = d),
          _date('recordDate', 'تاريخ القيد', _record, (d) => _record = d),
          _date('effectiveDate', _type == 'rights' ? 'تاريخ إدراج الأسهم (اختياري)' : 'تاريخ التنفيذ', _effective, (d) => _effective = d),
          if (_type == 'rights') ...[
            _number(_price, 'subscriptionPrice', 'سعر الاكتتاب للسهم (ج.م)'),
            _date('subscriptionStart', 'بداية الاكتتاب', _subStart, (d) => _subStart = d),
            _date('subscriptionEnd', 'نهاية الاكتتاب', _subEnd, (d) => _subEnd = d),
          ],
          if (_type == 'spinoff') ...[
            _number(_allocation, 'allocationPercent', 'نسبة التكلفة المنقولة (%)', hint: 'اتركها فارغة إن لم تُعلن بعد: تبقى التكلفة معلّقة ولا يُحسب ربح أو خسارة غير محققة.'),
          ],
          FormSection(
            child: ChoiceGroup(label: context.t('كسور الأسهم'), children: [
              for (final e in _fractions.entries)
                if (_type != 'rights' || e.key != 'cash_in_lieu') ChoicePill(label: context.t(e.value), selected: _fraction == e.key, onTap: () {
                  setState(() => _fraction = e.key);
                  _changed();
                }),
            ]),
          ),
          if (_fraction == 'cash_in_lieu' && _type != 'rights')
            FormSection(top: 12, child: MoneyField(label: context.t('المبلغ المدفوع عن الكسور'), controller: _cashInLieu, error: err('cashInLieu'), onChanged: (_) => _changed())),
          FormSection(
            child: ChoiceGroup(label: context.t('التحقق'), children: [
              for (final k in const ['unverified', 'user_verified']) ChoicePill(label: context.t(_verifications[k]!), selected: _verification == k, onTap: () => setState(() => _verification = k)),
            ]),
          ),
          FormSection(child: MallyTextField(label: context.t('المصدر (رابط أو رقم الإفصاح)'), controller: _source, maxLength: 300, error: err('sourceReference'), onChanged: (_) => touch())),
          FormSection(top: 12, child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2, maxLength: 500, error: err('notes'), onChanged: (_) => touch())),
          if (_type != 'rights')
            FormSection(
              child: GlassSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: ToggleRow(
                  title: context.t('تطبيقه على الرصيد الآن'),
                  subtitle: context.t(future ? 'تاريخ التنفيذ في المستقبل: يُسجَّل كمعلن وتطبّقه عند تنفيذه.' : 'بدون ذلك يُسجَّل كمعلن فقط ولا يتغير الرصيد.'),
                  value: _apply && !future,
                  onChanged: (v) => setState(() => _apply = v),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(context.t('المعاينة قبل الحفظ'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
          const SizedBox(height: 8),
          if (!_complete)
            Text(context.t('أكمل الحقول المطلوبة لتظهر المعاينة.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
          else if (_previewError != null)
            Text(context.t(_previewError!), style: TextStyle(fontSize: 12.5, color: p.expense))
          else if (_preview != null)
            _ImpactCard(
              impact: _preview!,
              result: _preview!['result'] is Map ? _preview!.objOr('result') : null,
              rights: _preview!['rights'] is Map ? _preview!.objOr('rights') : null,
              applied: false,
              title: context.t('المعاينة'),
            ),
        ],
      ],
    );
  }
}
