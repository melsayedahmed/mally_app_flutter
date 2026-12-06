import 'package:decimal/decimal.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/advanced_investments_repository.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../parity/parity_kit.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../wealth/kit.dart';

// IPO / follow-on / rights applications and rights positions (web
// SubscriptionApplicationPage, OfferingDetailPage, RightsCard and their forms).
// A record of what you applied for, paid, were allocated, received and got
// back: nothing is sent to a broker. Every figure (required funding, held,
// expected refund, shortfall, rights remaining) is the server's.

Money _m(Json j, String k) => Money.parse(j.text(k, '0'));
String _l(BuildContext c, String table, String? key) => c.t(InvestLabels.of(table, key));

/// A quantity or price without trailing zeros («100.0000» → «100»).
String q4(Object? v) {
  if (v == null) return '—';
  final s = '$v';
  if (!s.contains('.')) return s;
  final t = s.replaceFirst(RegExp(r'0+$'), '');
  return t.endsWith('.') ? t.substring(0, t.length - 1) : t;
}

String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
String _day(BuildContext c, Object? iso) => iso == null ? '—' : c.longDate(parseDay('$iso'));
bool _signedQtyOk(String t) => RegExp(r'^-?\d{1,14}(\.\d{1,4})?$').hasMatch(t.trim()) && Decimal.parse(t.trim()) != Decimal.zero;

Future<T> _labels<T>(Future<T> Function() load) async {
  await InvestLabels.load();
  return load();
}

// ---------------------------------------------------------------- the application

class ApplicationScreen extends StatelessWidget {
  const ApplicationScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('طلب الاكتتاب'),
      body: ServerView<Json>(
        load: () => _labels(() => repo.application(id)),
        builder: (context, d, _) => _ApplicationBody(id: id, d: d),
      ),
    );
  }
}

class _ApplicationBody extends StatelessWidget {
  const _ApplicationBody({required this.id, required this.d});

  final int id;
  final Json d;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    final p = context.palette;
    final a = d.objOr('application');
    final o = d.objOr('offering');
    final f = d.objOr('financials');
    final status = a.text('status');
    final submitted = status == 'submitted';
    final isFinal = a['allocationFinalOn'] != null;
    final allocations = d.list('allocations');
    final live = allocations.where((l) => l['voidedAt'] == null).toList();
    final expectedRefund = f['expectedRefund'] == null ? null : _m(f, 'expectedRefund');
    final canRefund = (isFinal || status == 'rejected' || status == 'cancelled') && expectedRefund != null && expectedRefund.isPositive;
    final canComplete = submitted && isFinal && _m(f, 'held').isZero && _m(f, 'undeliveredCost').isZero;

    Future<void> step(String s, String done, [Json body = const {}]) async => runAction(context, () => repo.applicationStep(id, s, body), done);
    Future<void> withReason(String title, String message, Future<void> Function(String) call) async {
      final reason = await askReason(context, title: context.t(title), message: context.t(message), confirmLabel: context.t('تأكيد'));
      if (reason != null && reason.isNotEmpty && context.mounted) await runAction(context, () => call(reason), 'تم');
    }

    Future<void> confirmStep(String title, String message, String s, String done) async {
      if (await confirmAction(context, title: context.t(title), message: context.t(message), confirmLabel: context.t('تأكيد'), destructive: false) && context.mounted) await step(s, done);
    }

    final actions = <(String, VoidCallback)>[
      if (status == 'draft') ('قدّمته — تسجيل التقديم', () => openForm(context, ApplicationSubmitScreen(d: d))),
      if (status != 'cancelled' && status != 'rejected') ('تعديل', () => openForm(context, ApplicationFormScreen(editing: d))),
      if (submitted && !isFinal) ('تسجيل دفع', () => openForm(context, SubscriptionPaymentScreen(d: d))),
      if (submitted && !isFinal) ('نتيجة تخصيص', () => openForm(context, AllocationResultScreen(d: d))),
      if (submitted && !isFinal) ('النتيجة نهائية', () => openForm(context, AllocationFinalScreen(d: d))),
      if (submitted && isFinal && f['shortfall'] != null) ('تسجيل الدفعة المتبقية', () => openForm(context, SubscriptionPaymentScreen(d: d))),
      if (canRefund) ('تسجيل استرداد', () => openForm(context, SubscriptionRefundScreen(d: d))),
      if (canRefund) ('رسوم محتجزة', () => openForm(context, SubscriptionChargeScreen(d: d))),
      if (canComplete) ('إكمال الطلب', () => confirmStep('إكمال الطلب', 'النتيجة نهائية، كل الأسهم المخصصة مستلمة، ولم يعد أي مبلغ محجوزاً. يُغلق الطلب كمكتمل (يمكن إعادة فتحه).', 'complete', 'اكتمل الطلب')),
      if (submitted && isFinal && _m(f, 'refunded').isZero && _m(f, 'retained').isZero)
        ('النتيجة ليست نهائية', () => confirmStep('النتيجة ليست نهائية', 'تعود النتيجة «جزئية» ولا يُحسب الاسترداد المستحق حتى تسجلها نهائية مرة أخرى.', 'allocation-final/undo', 'تم')),
      if (submitted && live.isEmpty) ('رُفض الطلب', () => withReason('رُفض الطلب', 'كما أبلغتك الجهة. المبلغ المدفوع يبقى مستحق الاسترداد حتى تسجله.', (r) => repo.applicationStep(id, 'reject', {'reason': r}))),
      if ((submitted && live.isEmpty) || status == 'draft')
        (status == 'draft' ? 'إلغاء المسودة' : 'إلغاء الطلب', () => withReason('إلغاء الطلب', 'تعود الحقوق المستخدمة (إن وُجدت). المبلغ المدفوع يبقى مستحق الاسترداد حتى تسجله.', (r) => repo.applicationStep(id, 'cancel', {'reason': r}))),
      if (status == 'completed') (a['outcomeReview'] != null ? 'تعديل المراجعة' : 'مراجعة النتيجة', () => openForm(context, ApplicationReviewScreen(d: d))),
      if (status == 'completed') ('إعادة فتح', () => confirmStep('إعادة فتح الطلب', 'يعود الطلب «مقدَّماً» لتصحيح مدفوعاته أو نتيجته، ثم تكمله من جديد.', 'reopen', 'أُعيد فتح الطلب')),
      if (status == 'draft')
        ('حذف المسودة', () async {
          if (!await confirmAction(context, title: context.t('حذف المسودة'), message: context.t('مسودة لم تُقدَّم: لا مدفوعات ولا نتائج عليها.'), confirmLabel: context.t('حذف'))) return;
          if (context.mounted && await runAction(context, () => repo.deleteApplication(id), 'حُذفت المسودة') && context.mounted) Navigator.of(context).pop();
        }),
    ];

    final delivered = Decimal.parse(f.text('deliveredQuantity', '0')) + Decimal.parse(f.text('linkedQuantity', '0'));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      Text('${o.text('companyName')}${o['symbol'] != null ? ' · ${o.text('symbol')}' : ''}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
      const SizedBox(height: 4),
      Wrap(spacing: 6, runSpacing: 6, children: [
        ToneBadge(label: _l(context, 'OFFERING_TYPE_LABELS', o.text('offeringType')), tone: Tone.neutral),
        ToneBadge(label: _l(context, 'APPLICATION_STATE_LABELS', d.text('state')), tone: Tone.brand),
        if (a.flag('historical')) ToneBadge(label: context.t('سجل سابق'), tone: Tone.neutral),
        ToneBadge(label: context.t(a.text('verification') == 'user_verified' ? 'تحققت منه' : 'غير متحقق منه'), tone: a.text('verification') == 'user_verified' ? Tone.good : Tone.warn),
      ]),
      const SizedBox(height: 4),
      Text(
        context.t('{0} · قُدِّم {1}', [a.text('portfolioName'), _day(context, a['applicationDate'])]) + (a['referenceNumber'] != null ? context.t(' · مرجع {0}', [a.text('referenceNumber')]) : ''),
        style: TextStyle(fontSize: 12, color: p.textMuted),
      ),
      const SizedBox(height: 10),
      StatGrid(children: [
        StatTile(label: context.t('الدفع'), child: Text(_l(context, 'PAYMENT_STATUS_LABELS', f.str('paymentStatus')), style: const TextStyle(fontSize: 13.5))),
        StatTile(label: context.t('التخصيص'), child: Text(_l(context, 'ALLOCATION_STATUS_LABELS', f.str('allocationStatus')), style: const TextStyle(fontSize: 13.5))),
        StatTile(label: context.t('الاسترداد'), child: Text(_l(context, 'REFUND_STATUS_LABELS', f.str('refundStatus')), style: const TextStyle(fontSize: 13.5))),
        StatTile(label: context.t('محجوز للطلب'), hint: context.t('ليس نقداً متاحاً ولا قيمة سوقية'), child: SignedMoney(_m(f, 'held'))),
      ]),
      if (d.strings('nextSteps').isNotEmpty) ...[
        const SizedBox(height: 10),
        InfoCard(text: '${context.t('الخطوة التالية')}\n${d.strings('nextSteps').map((s) => '• ${context.t(s)}').join('\n')}', icon: LucideIcons.listChecks, tone: p.brandText),
      ],
      if (actions.isNotEmpty) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final (label, onTap) in actions) ActionChip(label: Text(context.t(label)), onPressed: onTap)]),
      ],
      if (a['closedReason'] != null || a['outcomeReview'] != null) ...[
        const SizedBox(height: 10),
        InfoCard(text: a['closedReason'] != null ? context.t('السبب: {0}', [a.text('closedReason')]) : context.t('مراجعتك: {0}', [a.text('outcomeReview')]), icon: LucideIcons.messageSquareText),
      ],
      PageHeading(context.t('المبالغ والكميات')),
      FigureCard(children: [
        FigureRow(
          label: context.t('التمويل المطلوب'),
          hint: '${q4(a['requestedQuantity'])} × ${q4(a['subscriptionPrice'])}${_m(a, 'expectedFees').isZero ? '' : context.t(' + رسوم متوقعة {0}', [a.text('expectedFees')])}',
          value: SignedMoney(_m(f, 'requiredFunding')),
        ),
        FigureRow(label: context.t('المدفوع فعلاً'), value: SignedMoney(_m(f, 'paid'))),
        FigureRow(label: context.t('محجوز للطلب'), value: SignedMoney(_m(f, 'held'))),
        FigureRow(label: context.t('المخصص'), hint: f['unallocatedQuantity'] != null ? context.t('غير مخصص {0}', [q4(f['unallocatedQuantity'])]) : context.t('قبل النتيجة النهائية'), value: Text(q4(f['allocatedQuantity']))),
        FigureRow(label: context.t('التكلفة الفعلية للمخصص'), hint: context.t('السعر × الكمية + الرسوم والضرائب'), value: SignedMoney(_m(f, 'allocatedCost'))),
        FigureRow(label: context.t('مستلم في المحفظة'), hint: Decimal.parse(f.text('linkedQuantity', '0')) > Decimal.zero ? context.t('منها {0} مربوطة بعملية سابقة', [q4(f['linkedQuantity'])]) : null, value: Text(q4(delivered.toString()))),
        FigureRow(label: context.t('الاسترداد المستحق'), hint: context.t('لا يُضاف للنقدية قبل استلامه'), value: expectedRefund == null ? const Text('—') : SignedMoney(expectedRefund)),
        FigureRow(label: context.t('الاسترداد المستلم'), value: SignedMoney(_m(f, 'refunded'))),
        FigureRow(label: context.t('رسوم احتُجزت'), value: SignedMoney(_m(f, 'retained'))),
        if (f['shortfall'] != null) FigureRow(label: context.t('عجز في المدفوع'), hint: context.t('تكلفة الأسهم المخصصة أكبر من المحجوز'), strong: true, value: SignedMoney(-_m(f, 'shortfall'), signed: true)),
      ]),
      PageHeading(context.t('نتائج التخصيص والأسهم المستلمة')),
      Text(
        '${isFinal ? context.t('النتيجة نهائية منذ {0}{1}.', [_day(context, a['allocationFinalOn']), a['allocationReference'] != null ? ' — ${a.text('allocationReference')}' : '']) : context.t('النتيجة لم تُسجَّل كنهائية بعد.')} ${context.t('تُضاف الأسهم إلى المحفظة عند تسجيل استلامها فقط، مرة واحدة.')}',
        style: TextStyle(fontSize: 12, color: p.textMuted),
      ),
      const SizedBox(height: 8),
      if (allocations.isEmpty)
        Text(context.t(isFinal ? 'لم يُخصَّص لهذا الطلب أي أسهم.' : 'لا توجد نتائج مسجلة.'), style: TextStyle(color: p.textMuted))
      else
        for (final l in allocations) _AllocationTile(d: d, l: l),
      if (d.list('candidates').isNotEmpty && status != 'completed') ...[
        PageHeading(context.t('عمليات شراء مسجلة قد تكون أسهم هذا الطلب')),
        Text(context.t('نفس السهم أو سعر الاكتتاب منذ تاريخ الطلب. إن كانت إحداها أسهم هذا الاكتتاب فاربطها بالتخصيص بدلاً من إضافة أسهم جديدة.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 6),
        FigureCard(children: [
          for (final c in d.list('candidates'))
            FigureRow(
              label: '${_day(context, c['tradeDate'])} · ${c.text('assetName')}',
              hint: '${q4(c['quantity'])} × ${q4(c['unitPrice'])}${c.flag('linked') ? ' · ${context.t('مرتبطة بسجل آخر')}' : ''}',
              value: SignedMoney(_m(c, 'netAmount')),
            ),
        ]),
      ],
      PageHeading(context.t('الحركات النقدية للطلب')),
      if (d.list('cash').isEmpty)
        Text(context.t('لا توجد مدفوعات أو استردادات مسجلة — لم يُخصم شيء من أي رصيد.'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (final c in d.list('cash'))
            InkWell(
              onTap: c['reversedAt'] == null && const {'payment', 'refund', 'charge'}.contains(c.text('role')) && status != 'completed'
                  ? () => withReason(context.t('التراجع عن {0}', [_l(context, 'SUBSCRIPTION_CASH_ROLE_LABELS', c.text('role'))]),'تُعكس العملية (مع حركة المحفظة المسجلة معها إن وُجدت) وتبقى في السجل مع السبب.', (r) => repo.undoApplicationCash(id, c.intOr('transactionId'), r))
                  : null,
              child: FigureRow(
                label: _l(context, 'SUBSCRIPTION_CASH_ROLE_LABELS', c.text('role')) + (c['reversedAt'] != null ? ' (${context.t('معكوسة')})' : ''),
                hint: [
                  _day(context, c['date']),
                  if (c['reference'] != null) context.t('مرجع {0}', [c.text('reference')]),
                  if (c['walletName'] != null) '${context.t(c.text('role') == 'funding' ? 'من' : 'إلى')} ${c.text('walletName')}',
                  if (c['reversedAt'] != null) c.text('reversalReason'),
                  if (c['reversedAt'] == null && const {'payment', 'refund', 'charge'}.contains(c.text('role')) && status != 'completed') context.t('اضغط للتراجع'),
                ].join(' · '),
                value: SignedMoney(_m(c, 'amount')),
              ),
            ),
        ]),
      if (d['rights'] is Json) ...[
        PageHeading(context.t('الحقوق المستخدمة')),
        Text(
          context.t('{0} حق من «{1}» (المتبقي الآن {2}).{3}', [q4(a['rightsQuantity']), d.objOr('rights').objOr('action').text('assetName'), q4(d.objOr('rights').objOr('position')['remaining']), '']),
          style: TextStyle(fontSize: 12.5, color: p.text),
        ),
      ],
      PageHeading(context.t('تفاصيل الطلب')),
      FigureCard(children: [
        FigureRow(label: context.t('أُنشئ'), value: Text(_day(context, a.text('createdAt').split('T').first))),
        FigureRow(label: context.t('قُدِّم'), value: Text(a['submittedAt'] == null ? '—' : _day(context, a.text('submittedAt').split('T').first))),
        FigureRow(label: context.t('ملاحظات'), value: Text(a.text('notes', '—'))),
      ]),
      if (a['documentUrl'] != null) TextButton.icon(onPressed: () => openExternal(context, a.text('documentUrl')), icon: const Icon(LucideIcons.externalLink, size: 16), label: Text(context.t('مستند الطلب'))),
      FootNote(context.t('سجل لمتابعة طلبك فقط — لا يرسل التطبيق أي طلب لشركة السمسرة أو البورصة، ولا يُخصم أي مبلغ قبل أن تسجل الدفع بنفسك.')),
    ]);
  }
}

class _AllocationTile extends StatelessWidget {
  const _AllocationTile({required this.d, required this.l});

  final Json d;
  final Json l;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.invest;
    final a = d.objOr('application');
    final f = d.objOr('financials');
    final voided = l['voidedAt'] != null;
    final isFinal = a['allocationFinalOn'] != null;
    Future<void> reason(String title, String message, String step) async {
      final r = await askReason(context, title: context.t(title), message: context.t(message), confirmLabel: context.t('تأكيد'));
      if (r != null && r.isNotEmpty && context.mounted) await runAction(context, () => repo.allocationStep(l.intOr('id'), step, {'reason': r}), 'تم');
    }

    final actions = <(String, VoidCallback)>[
      if (!voided && a.text('status') == 'submitted') ...[
        if (l['transactionId'] == null) ...[
          ('استلمت الأسهم', () => openForm(context, DeliverSharesScreen(d: d, allocation: l))),
          if (_m(f, 'paid').isZero) ('ربط بعملية مسجلة', () => openForm(context, LinkPurchaseScreen(d: d, allocation: l))),
          if (!isFinal) ('إلغاء النتيجة', () => reason('إلغاء نتيجة التخصيص', 'تبقى في السجل ملغاة مع السبب.', 'void')),
        ] else
          (
            'التراجع عن الاستلام',
            () => reason(
                  'التراجع عن الاستلام',
                  l.flag('linkedExisting') ? 'يُفك الربط فقط؛ عملية الشراء السابقة تبقى كما هي.' : 'تُعكس عملية الشراء (تبقى في السجل مع السبب) ويعود المبلغ للمحجوز. يُرفض إن كانت عمليات لاحقة تعتمد على هذه الأسهم.',
                  'undo-delivery',
                ),
          ),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: voided ? 0.6 : 1,
        child: GlassSurface(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(
                  '${q4(l['quantity'])} ${context.t('سهم ×')} ${q4(l['unitPrice'])}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong, decoration: voided ? TextDecoration.lineThrough : null),
                ),
              ),
              SignedMoney(_m(l, 'cost')),
            ]),
            Text(
              [
                context.t('نتيجة {0}{1}', [_day(context, l['resultDate']), l['reference'] != null ? ' · ${l.text('reference')}' : '']),
                if (!_m(l, 'fees').isZero || !_m(l, 'taxes').isZero) context.t('(شامل رسوم {0} وضرائب {1})', [l.text('fees'), l.text('taxes')]),
                if (l['deliveredOn'] != null) context.t('استُلمت {0}', [_day(context, l['deliveredOn'])]) + (l.flag('linkedExisting') ? context.t(' (مربوطة بعملية سابقة)') : ''),
                if (l['deliveredOn'] == null && l['expectedDeliveryDate'] != null) context.t('إيداع متوقع {0}', [_day(context, l['expectedDeliveryDate'])]),
                if (voided) context.t('ملغاة: {0}', [l.text('voidReason')]),
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final (label, onTap) in actions) ActionChip(label: Text(context.t(label)), onPressed: onTap)]),
            ],
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- application form

class ApplicationFormScreen extends StatefulWidget {
  const ApplicationFormScreen({super.key, this.offeringId, this.editing});

  final int? offeringId;
  final Json? editing;

  @override
  State<ApplicationFormScreen> createState() => _ApplicationFormScreenState();
}

class _ApplicationFormScreenState extends State<ApplicationFormScreen> with FormStateKit {
  late final Json? _a = widget.editing?.objOr('application');
  late int? _offering = _a?.intOrNull('offeringId') ?? widget.offeringId;
  late int? _portfolio = _a?.intOrNull('portfolioId');
  late DateTime _date = _a == null ? today() : parseDay(_a.text('applicationDate'));
  late final _qty = TextEditingController(text: _a == null ? '' : q4(_a['requestedQuantity']));
  late final _price = TextEditingController(text: _a == null ? '' : q4(_a['subscriptionPrice']));
  late final _fees = TextEditingController(text: _a == null || _m(_a, 'expectedFees').isZero ? '' : _a.text('expectedFees'));
  late int? _rights = _a?.intOrNull('rightsActionId');
  late final _rightsQty = TextEditingController(text: _a?['rightsQuantity'] == null ? '' : q4(_a!['rightsQuantity']));
  late final _ref = TextEditingController(text: _a?.str('referenceNumber') ?? '');
  late final _url = TextEditingController(text: _a?.str('documentUrl') ?? '');
  late final _notes = TextEditingController(text: _a?.str('notes') ?? '');
  late bool _historical = _a?.flag('historical') ?? false;
  late String _verification = _a?.text('verification', 'unverified') ?? 'unverified';
  List<Json>? _offerings;
  List<(int, String)>? _portfolios;
  List<Json> _rightsList = const [];

  bool get _locked => _a != null && _a.text('status') != 'draft';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      try {
        await InvestLabels.load();
        final offerings = await repos.parity.invest.offerings();
        final overview = await repos.investments.overview();
        final rights = await repos.parity.invest.rights();
        if (!mounted) return;
        setState(() {
          _offerings = [for (final o in offerings) if (o['offeringId'] != null && (o.text('state') != 'cancelled' || o.intOrNull('offeringId') == _offering)) o];
          _portfolios = [for (final p in overview.portfolios) if (p.status == 'active' || p.id == _portfolio) (p.id, p.name)];
          _rightsList = rights;
        });
      } on WriteFailure catch (e) {
        if (mounted) setState(() => (_offerings = const [], _portfolios = const [], formError = e.message));
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_qty, _price, _fees, _rightsQty, _ref, _url, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Json? get _selected {
    if (widget.editing != null) return {...widget.editing!.objOr('offering'), 'offeringId': widget.editing!.objOr('offering')['id']};
    return _offerings?.where((o) => o.intOrNull('offeringId') == _offering).firstOrNull;
  }

  Money? get _amount {
    final price = _price.text.trim().isEmpty ? (_selected?.str('offerPrice') ?? '') : _price.text.trim();
    if (!decimalOk(_qty.text) || !decimalOk(price)) return null;
    return Money.parse((Decimal.parse(_qty.text.trim()) * Decimal.parse(price)).round(scale: 2).toString());
  }

  @override
  Widget build(BuildContext context) {
    final o = _selected;
    final rightsChoices = [
      for (final r in _rightsList)
        if (r.objOr('action').intOrNull('offeringId') == _offering && r.objOr('action').intOrNull('portfolioId') == _portfolio && r.objOr('action').text('status') != 'cancelled') r,
    ];
    final amount = _amount;
    return FormPage(
      title: context.t(_a == null ? 'طلب اكتتاب جديد' : 'تعديل طلب الاكتتاب'),
      saveLabel: context.t(_a == null ? 'حفظ كمسودة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        final priceGiven = _price.text.trim().isNotEmpty;
        if (invalid({
          if (_a == null && _offering == null) 'offeringId': 'اختر الطرح',
          if (_a == null && _portfolio == null) 'portfolioId': 'اختر المحفظة',
          if (!decimalOk(_qty.text)) 'requestedQuantity': 'الكمية المطلوبة رقم موجب بحد أقصى 4 منازل عشرية',
          if (priceGiven && !decimalOk(_price.text)) 'subscriptionPrice': 'سعر الاكتتاب رقم موجب بحد أقصى 4 منازل عشرية',
          if (!priceGiven && o?['offerPrice'] == null) 'subscriptionPrice': 'سعر الطرح غير محدد في الشروط: أدخله',
          if (_fees.text.trim().isNotEmpty && !amountOk(_fees.text, allowZero: true)) 'expectedFees': 'أدخل مبلغاً صحيحاً',
          if ((_rights == null) != (_rightsQty.text.trim().isEmpty)) 'rightsQuantity': 'اختر حق الاكتتاب وعدد الأسهم المكتتب فيها بالحقوق معاً',
          if (_rightsQty.text.trim().isNotEmpty && !decimalOk(_rightsQty.text)) 'rightsQuantity': 'عدد الأسهم بالحقوق رقم موجب بحد أقصى 4 منازل عشرية',
        })) {
          return;
        }
        final body = <String, Object?>{
          'applicationDate': isoDay(_date),
          'requestedQuantity': _qty.text.trim(),
          'rightsActionId': _rights,
          'rightsQuantity': _opt(_rightsQty),
          'subscriptionPrice': _opt(_price),
          'expectedFees': _fees.text.trim().isEmpty ? '0' : _fees.text.trim(),
          'referenceNumber': _opt(_ref),
          'documentUrl': _opt(_url),
          'notes': _opt(_notes),
          'verification': _verification,
        };
        final repo = Repos.of(context).parity.invest;
        final nav = Navigator.of(context);
        if (_a != null) {
          submit(() => repo.updateApplication(_a.intOr('id'), body), 'تم حفظ الطلب');
          return;
        }
        submit(() async {
          final id = await repo.createApplication({...body, 'offeringId': _offering, 'portfolioId': _portfolio, 'historical': _historical});
          if (id > 0) WidgetsBinding.instance.addPostFrameCallback((_) => nav.push(MaterialPageRoute<void>(builder: (_) => ApplicationScreen(id: id))));
        }, 'تم تسجيل الطلب كمسودة');
      },
      children: [
        FormSection(child: Notice(text: context.t('سجل لمتابعة طلبك فقط — لا يرسل التطبيق أي طلب لشركة السمسرة أو البورصة، ولا يُخصم أي مبلغ قبل أن تسجل الدفع بنفسك.'))),
        if (_a == null) ...[
          FormSection(
            child: _offerings == null
                ? Text(context.t('جارٍ التحميل…'))
                : _offerings!.isEmpty
                    ? Text(context.t('تابع طرحاً من تقويم الطروحات، أو أضف طرحاً من إعلانه الرسمي.'), style: TextStyle(color: context.palette.textMuted))
                    : ChoiceGroup(label: context.t('الطرح'), error: err('offeringId'), children: [
                        for (final x in _offerings!)
                          ChoicePill(
                            label: '${x.text('companyName')}${x['symbol'] != null ? ' (${x.text('symbol')})' : ''} — ${_l(context, 'OFFERING_TYPE_LABELS', x.text('offeringType'))}',
                            selected: _offering == x.intOrNull('offeringId'),
                            onTap: () => setState(() => (_offering = x.intOrNull('offeringId'), _rights = null, dirty = true)),
                          ),
                      ]),
          ),
          FormSection(
            child: _portfolios == null
                ? const SizedBox.shrink()
                : ChoiceGroup(label: context.t('المحفظة الاستثمارية'), error: err('portfolioId'), children: [
                    for (final (id, name) in _portfolios!) ChoicePill(label: name, selected: _portfolio == id, onTap: () => setState(() => (_portfolio = id, _rights = null, dirty = true))),
                  ]),
          ),
        ],
        if (!_locked) FormSection(child: PickDate(label: context.t('تاريخ تقديم الطلب'), value: _date, error: err('applicationDate'), onChanged: (d) => setState(() => (_date = d, dirty = true)))),
        FormSection(child: MallyTextField(label: context.t('الكمية المطلوبة (سهم)'), controller: _qty, enabled: !_locked, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('requestedQuantity'), onChanged: (_) => touch())),
        FormSection(
          child: MallyTextField(
            label: context.t('سعر الاكتتاب للسهم'),
            controller: _price,
            enabled: !_locked,
            ltr: true,
            hint: o?['offerPrice'] != null ? q4(o!['offerPrice']) : null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            error: err('subscriptionPrice') ?? (o == null ? null : context.t(o['offerPrice'] != null ? 'فارغ = سعر الطرح' : 'سعر الطرح غير محدد في الشروط: أدخله')),
            onChanged: (_) => touch(),
          ),
        ),
        FormSection(child: MoneyField(label: context.t('الرسوم المتوقعة'), controller: _fees, error: err('expectedFees'), onChanged: (_) => touch())),
        if (o?['offeringType'] == 'rights') ...[
          FormSection(
            child: ChoiceGroup(label: context.t('حق الاكتتاب'), error: err('rightsActionId'), children: [
              ChoicePill(label: context.t('بدون حقوق (سجل سابق فقط)'), selected: _rights == null, onTap: _locked ? () {} : () => setState(() => (_rights = null, dirty = true))),
              for (final r in rightsChoices)
                ChoicePill(
                  label: context.t('{0} — متبقٍ {1}', [r.objOr('action').text('assetName'), q4(r.objOr('position')['remaining'])]),
                  selected: _rights == r.objOr('action').intOrNull('id'),
                  onTap: _locked ? () {} : () => setState(() => (_rights = r.objOr('action').intOrNull('id'), dirty = true)),
                ),
            ]),
          ),
          if (rightsChoices.isEmpty) FormSection(child: Text(context.t('سجّل أحقيتك من صفحة الطرح أولاً'), style: TextStyle(fontSize: 12, color: context.palette.textMuted))),
          FormSection(child: MallyTextField(label: context.t('منها بالحقوق (سهم)'), controller: _rightsQty, enabled: !_locked, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('rightsQuantity'), onChanged: (_) => touch())),
        ],
        FormSection(
          child: Notice(
            text: '${context.t('قيمة الطلب:')} ${amount == null ? '—' : moneyLabel(context, amount)}${amount != null && _fees.text.trim().isNotEmpty ? context.t(' + رسوم متوقعة {0}', [_fees.text.trim()]) : ''} ${context.t('— تمويل مطلوب، لا يُخصم من أي رصيد.')}',
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('رقم الطلب / المرجع (إن وُجد)'), controller: _ref, maxLength: 100, error: err('referenceNumber'), onChanged: (_) => touch())),
        FormSection(child: MallyTextField(label: context.t('رابط مستند الطلب'), controller: _url, ltr: true, hint: 'https://', error: err('documentUrl'), onChanged: (_) => touch())),
        FormSection(
          child: ChoiceGroup(label: context.t('التحقق'), children: [
            ChoicePill(label: context.t('غير متحقق منه'), selected: _verification == 'unverified', onTap: () => setState(() => (_verification = 'unverified', dirty = true))),
            ChoicePill(label: context.t('تحققت منه من إيصال / كشف رسمي'), selected: _verification == 'user_verified', onTap: () => setState(() => (_verification = 'user_verified', dirty = true))),
          ]),
        ),
        if (_a == null)
          FormSection(
            child: ToggleRow(
              title: context.t('طلب سابق (سجل تاريخي)'),
              subtitle: context.t('لاكتتاب تم قبل البدء في استخدام هذا القسم: بتواريخه الفعلية، دون التقيد بفترة الطرح الحالية. إن كانت أسهمه مسجلة بالفعل كعملية شراء فاربطها بدلاً من إضافتها مرة أخرى.'),
              value: _historical,
              onChanged: (v) => setState(() => (_historical = v, dirty = true)),
            ),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 1000, error: err('notes'), onChanged: (_) => touch())),
      ],
    );
  }
}

// ---------------------------------------------------------------- steps

/// The form behind each step: dates, amounts, quantities and text, as the web's modals.
class _StepForm extends StatefulWidget {
  const _StepForm({required this.title, required this.notice, required this.fields, required this.send, required this.done, this.saveLabel, this.extra});

  final String title;
  final String? notice;
  final List<_Field> fields;
  final Future<void> Function(Json values, Map<String, Object?> extra) send;
  final String done;
  final String? saveLabel;

  /// A choice with a wallet (payment source / refund destination).
  final _WalletMode? extra;

  @override
  State<_StepForm> createState() => _StepFormState();
}

enum _Kind { date, optionalDate, money, optionalMoney, qty, optionalPrice, price, signedQty, text, optionalText, longText }

class _Field {
  const _Field(this.key, this.label, this.kind, {this.initial, this.hint});

  final String key;
  final String label;
  final _Kind kind;
  final String? initial;
  final String? hint;
}

class _WalletMode {
  const _WalletMode({required this.key, required this.label, required this.options, required this.walletWhen, this.note});

  final String key;
  final String label;
  final Map<String, String> options;
  final String walletWhen;
  final String Function(String value)? note;
}

class _StepFormState extends State<_StepForm> with FormStateKit {
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.kind != _Kind.date && f.kind != _Kind.optionalDate) f.key: TextEditingController(text: f.initial ?? ''),
  };
  late final Map<String, DateTime?> _dates = {
    for (final f in widget.fields)
      if (f.kind == _Kind.date) f.key: f.initial == null ? today() : parseDay(f.initial!) else if (f.kind == _Kind.optionalDate) f.key: f.initial == null ? null : parseDay(f.initial!),
  };
  late String? _choice = widget.extra?.options.keys.first;
  int? _wallet;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    if (widget.extra != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final w = await movableWallets(context);
          if (mounted) setState(() => _wallets = w);
        } catch (_) {
          if (mounted) setState(() => _wallets = const []);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.extra;
    return FormPage(
      title: context.t(widget.title),
      saveLabel: context.t(widget.saveLabel ?? 'تسجيل'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        final found = <String, String>{};
        final values = <String, Object?>{};
        for (final f in widget.fields) {
          final t = _text[f.key]?.text.trim() ?? '';
          switch (f.kind) {
            case _Kind.date:
              values[f.key] = isoDay(_dates[f.key]!);
            case _Kind.optionalDate:
              values[f.key] = _dates[f.key] == null ? null : isoDay(_dates[f.key]!);
            case _Kind.money:
              if (!amountOk(t)) found[f.key] = 'أدخل مبلغاً صحيحاً';
              values[f.key] = t;
            case _Kind.optionalMoney:
              if (t.isNotEmpty && !amountOk(t, allowZero: true)) found[f.key] = 'أدخل مبلغاً صحيحاً';
              values[f.key] = t.isEmpty ? '0' : t;
            case _Kind.qty || _Kind.price:
              if (!decimalOk(t)) found[f.key] = 'رقم موجب بحد أقصى 4 منازل عشرية';
              values[f.key] = t;
            case _Kind.optionalPrice:
              if (t.isNotEmpty && !decimalOk(t)) found[f.key] = 'رقم موجب بحد أقصى 4 منازل عشرية';
              values[f.key] = t.isEmpty ? null : t;
            case _Kind.signedQty:
              if (!_signedQtyOk(t)) found[f.key] = 'التعديل رقم موجب أو سالب بحد أقصى 4 منازل عشرية';
              values[f.key] = t;
            case _Kind.text || _Kind.longText:
              if (t.isEmpty) found[f.key] = 'هذا الحقل مطلوب';
              values[f.key] = t;
            case _Kind.optionalText:
              values[f.key] = t.isEmpty ? null : t;
          }
        }
        if (x != null && _choice == x.walletWhen && _wallet == null) found['walletId'] = 'اختر المحفظة';
        if (invalid(found)) return;
        final extra = <String, Object?>{if (x != null) ...{x.key: _choice, 'walletId': _choice == x.walletWhen ? _wallet : null}};
        submit(() => widget.send(values, extra), widget.done);
      },
      children: [
        if (widget.notice != null) FormSection(child: Notice(text: context.t(widget.notice!))),
        for (final f in widget.fields)
          FormSection(
            child: switch (f.kind) {
              _Kind.date => PickDate(label: context.t(f.label), value: _dates[f.key]!, error: err(f.key), onChanged: (d) => setState(() => (_dates[f.key] = d, dirty = true))),
              _Kind.optionalDate => OptionalDateChoice(label: context.t(f.label), value: _dates[f.key], error: err(f.key), onChanged: (d) => setState(() => (_dates[f.key] = d, dirty = true))),
              _Kind.money || _Kind.optionalMoney => MoneyField(label: context.t(f.label), controller: _text[f.key]!, error: err(f.key) ?? (f.hint == null ? null : context.t(f.hint!)), onChanged: (_) => touch()),
              _Kind.qty || _Kind.price || _Kind.optionalPrice || _Kind.signedQty => MallyTextField(
                  label: context.t(f.label),
                  controller: _text[f.key]!,
                  ltr: true,
                  hint: f.hint,
                  keyboardType: TextInputType.numberWithOptions(decimal: true, signed: f.kind == _Kind.signedQty),
                  error: err(f.key),
                  onChanged: (_) => touch(),
                ),
              _Kind.text || _Kind.optionalText || _Kind.longText => MallyTextField(
                  label: context.t(f.label),
                  controller: _text[f.key]!,
                  maxLines: f.kind == _Kind.longText ? 5 : 1,
                  maxLength: f.kind == _Kind.longText ? 2000 : 300,
                  error: err(f.key),
                  onChanged: (_) => touch(),
                ),
            },
          ),
        if (x != null) ...[
          FormSection(
            child: ChoiceGroup(label: context.t(x.label), children: [
              for (final o in x.options.entries) ChoicePill(label: context.t(o.value).split(' (').first, selected: _choice == o.key, onTap: () => setState(() => (_choice = o.key, dirty = true))),
            ]),
          ),
          if (x.note != null && _choice != null) FormSection(child: Text(x.note!(_choice!), style: TextStyle(fontSize: 12, color: context.palette.textMuted))),
          if (_choice == x.walletWhen) FormSection(child: WalletChoice(label: context.t('المحفظة'), wallets: _wallets, value: _wallet, error: err('walletId'), onChanged: (v) => setState(() => (_wallet = v, dirty = true)))),
        ],
      ],
    );
  }
}

int _appId(Json d) => d.objOr('application').intOr('id');

class ApplicationSubmitScreen extends StatelessWidget {
  const ApplicationSubmitScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) {
    final a = d.objOr('application');
    return _StepForm(
      title: 'تأكيد تقديم الطلب',
      notice: context.t('سجّل هذا فقط بعد أن قدّمت الطلب فعلاً لدى شركة السمسرة أو البنك (بتاريخ {0}).{1}', [_day(context, a['applicationDate']), a['rightsQuantity'] != null ? context.t(' تُحتسب {0} حق كمستخدمة من الآن.', [q4(a['rightsQuantity'])]) : '']),
      fields: [_Field('referenceNumber', 'رقم الطلب / المرجع (إن وُجد)', _Kind.optionalText, initial: a.str('referenceNumber'))],
      saveLabel: 'قدّمته',
      done: 'تم تسجيل تقديم الطلب',
      send: (v, _) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'submit', v),
    );
  }
}

class SubscriptionPaymentScreen extends StatelessWidget {
  const SubscriptionPaymentScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) {
    final f = d.objOr('financials');
    final outstanding = _m(f, 'outstanding');
    final cash = Money.parse(d.objOr('portfolio').text('cash', '0'));
    return _StepForm(
      title: 'تسجيل دفع الاكتتاب',
      notice: 'سجّله عند تأكيد الدفع فقط. يُحجز المبلغ للطلب (لا يُعد استثماراً ولا يدخل في القيمة السوقية) حتى التخصيص والاسترداد.',
      fields: [
        const _Field('date', 'تاريخ الدفع', _Kind.date),
        _Field('amount', 'المبلغ المدفوع', _Kind.money, initial: outstanding.isPositive ? plainAmount(outstanding) : null, hint: context.t('المتبقي من التمويل المطلوب {0}', [moneyLabel(context, outstanding)])),
        const _Field('reference', 'مرجع البنك / السمسار', _Kind.optionalText),
        const _Field('notes', 'ملاحظة', _Kind.optionalText),
      ],
      extra: _WalletMode(
        key: 'source',
        label: 'مصدر المبلغ',
        options: {for (final k in const ['portfolio_cash', 'wallet', 'new_capital']) k: InvestLabels.of('PAYMENT_SOURCE_LABELS', k)},
        walletWhen: 'wallet',
        note: (s) => context.t('{0}. نقدية المحفظة الآن {1}.', [context.t(InvestLabels.of('PAYMENT_SOURCE_LABELS', s)), moneyLabel(context, cash)]),
      ),
      done: 'تم تسجيل الدفع',
      send: (v, x) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'payments', {...v, ...x}),
    );
  }
}

class SubscriptionRefundScreen extends StatelessWidget {
  const SubscriptionRefundScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) {
    final f = d.objOr('financials');
    final expected = f['expectedRefund'] == null ? Money.zero : _m(f, 'expectedRefund');
    return _StepForm(
      title: 'تسجيل استرداد مستلم',
      notice: context.t('سجّله بعد استلام المبلغ فعلاً. المستحق حسب سجلاتك {0} (المحجوز ناقص تكلفة الأسهم غير المستلمة) — إن استلمت أقل فسجّل الفرق كرسوم محتجزة.', [moneyLabel(context, expected)]),
      fields: [
        const _Field('date', 'تاريخ الاستلام', _Kind.date),
        _Field('amount', 'المبلغ المستلم', _Kind.money, initial: expected.isPositive ? plainAmount(expected) : null),
        const _Field('reference', 'مرجع البنك / السمسار', _Kind.optionalText),
        const _Field('notes', 'ملاحظة', _Kind.optionalText),
      ],
      extra: _WalletMode(key: 'destination', label: 'وجهة المبلغ', options: {for (final k in const ['portfolio_cash', 'wallet']) k: InvestLabels.of('REFUND_DESTINATION_LABELS', k)}, walletWhen: 'wallet'),
      done: 'تم تسجيل الاسترداد',
      send: (v, x) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'refunds', {...v, ...x}),
    );
  }
}

class SubscriptionChargeScreen extends StatelessWidget {
  const SubscriptionChargeScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) => _StepForm(
        title: 'رسوم احتُجزت ولم تُرد',
        notice: 'ما خصمته الجهة من المبلغ المدفوع ولن يُرد (مصاريف، عمولة…). يُسجَّل كتكلفة من المبلغ المحجوز — وليس من النقدية.',
        fields: const [_Field('date', 'التاريخ', _Kind.date), _Field('amount', 'المبلغ', _Kind.money), _Field('reason', 'السبب كما في الكشف', _Kind.text)],
        done: 'تم تسجيل الرسوم المحتجزة',
        send: (v, _) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'charges', v),
      );
}

class AllocationResultScreen extends StatelessWidget {
  const AllocationResultScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) {
    final a = d.objOr('application');
    final left = Decimal.parse(a.text('requestedQuantity', '0')) - Decimal.parse(d.objOr('financials').text('allocatedQuantity', '0'));
    return _StepForm(
      title: 'نتيجة التخصيص',
      notice: context.t('الكمية المخصصة لك والسعر والرسوم كما في الإشعار الرسمي (المطلوب {0}، المتبقي حتى الآن {1}). لا تُضاف أسهم إلى المحفظة قبل تسجيل استلامها.', [q4(a['requestedQuantity']), q4(left.toString())]),
      fields: [
        const _Field('resultDate', 'تاريخ النتيجة', _Kind.date),
        const _Field('quantity', 'الكمية المخصصة (سهم)', _Kind.qty),
        _Field('unitPrice', 'السعر المحتسب للسهم', _Kind.optionalPrice, hint: q4(a['subscriptionPrice'])),
        const _Field('fees', 'الرسوم الفعلية', _Kind.optionalMoney, hint: 'تُضاف إلى تكلفة الأسهم'),
        const _Field('taxes', 'الضرائب الفعلية', _Kind.optionalMoney),
        const _Field('expectedDeliveryDate', 'موعد الإيداع المتوقع', _Kind.optionalDate),
        _Field('reference', 'مرجع / رابط إعلان النتيجة', _Kind.optionalText, initial: a.str('allocationReference')),
      ],
      done: 'تم تسجيل نتيجة التخصيص',
      send: (v, _) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'allocations', v),
    );
  }
}

class AllocationFinalScreen extends StatelessWidget {
  const AllocationFinalScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) {
    final a = d.objOr('application');
    final allocated = d.objOr('financials').text('allocatedQuantity', '0');
    return _StepForm(
      title: 'النتيجة النهائية للتخصيص',
      notice: Decimal.parse(allocated) == Decimal.zero
          ? 'لم تُسجَّل أي كمية مخصصة: ستُسجَّل النتيجة «لا تخصيص» ويصبح كل المبلغ المحجوز مستحق الاسترداد.'
          : context.t('المخصص {0} من {1} سهم. بعد ذلك يُحسب غير المخصص والاسترداد المستحق.', [q4(allocated), q4(a['requestedQuantity'])]),
      fields: [const _Field('date', 'تاريخ إعلان النتيجة النهائية', _Kind.date), _Field('reference', 'مرجع / رابط الإعلان الرسمي', _Kind.optionalText, initial: a.str('allocationReference'))],
      saveLabel: 'تأكيد النتيجة',
      done: 'تم تسجيل النتيجة كنهائية',
      send: (v, _) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'allocation-final', v),
    );
  }
}

class ApplicationReviewScreen extends StatelessWidget {
  const ApplicationReviewScreen({super.key, required this.d});

  final Json d;

  @override
  Widget build(BuildContext context) => _StepForm(
        title: 'مراجعة نتيجة الاكتتاب',
        notice: 'ماذا حدث (التخصيص، التكلفة، الاسترداد) وماذا ستفعل في المرة القادمة. 20 حرفاً على الأقل.',
        fields: [_Field('review', 'المراجعة', _Kind.longText, initial: d.objOr('application').str('outcomeReview'))],
        saveLabel: 'حفظ',
        done: 'تم حفظ المراجعة',
        send: (v, _) => Repos.of(context).parity.invest.applicationStep(_appId(d), 'review', v),
      );
}

/// The allocated shares arrived: added to the portfolio once, from the held money.
class DeliverSharesScreen extends StatefulWidget {
  const DeliverSharesScreen({super.key, required this.d, required this.allocation});

  final Json d;
  final Json allocation;

  @override
  State<DeliverSharesScreen> createState() => _DeliverSharesScreenState();
}

class _DeliverSharesScreenState extends State<DeliverSharesScreen> with FormStateKit {
  late final Json _o = widget.d.objOr('offering');
  late final List<Json> _assets = widget.d.list('assets');
  late int? _asset = (_assets.where((x) => x.intOrNull('id') == widget.d.objOr('application').intOrNull('assetId')).firstOrNull ??
          _assets.where((x) => _o['symbol'] != null && x['symbol'] == _o['symbol']).firstOrNull)
      ?.intOrNull('id');
  late DateTime _date = () {
    final e = widget.allocation.str('expectedDeliveryDate');
    final d = e == null ? null : parseDay(e);
    return d != null && !d.isAfter(today()) ? d : today();
  }();
  late final _name = TextEditingController(text: _o.text('companyName'));
  late final _symbol = TextEditingController(text: _o.str('symbol') ?? '');
  bool _askDuplicate = false;
  bool _notDuplicate = false;

  @override
  void dispose() {
    _name.dispose();
    _symbol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('استلام الأسهم المخصصة'),
        saveLabel: context.t('إضافة إلى المحفظة'),
        phase: phase,
        dirty: true,
        formError: formError == null ? null : context.t(formError!),
        onSave: () async {
          if (invalid({if (_asset == null && _name.text.trim().isEmpty) 'newAssetName': 'اختر السهم في المحفظة أو أدخل اسم سهم جديد'})) return;
          await submit(
            () => Repos.of(context).parity.invest.allocationStep(widget.allocation.intOr('id'), 'deliver', {
              'deliveredOn': isoDay(_date),
              'assetId': _asset,
              'newAssetName': _asset == null ? _name.text.trim() : null,
              'newAssetSymbol': _asset == null ? _opt(_symbol) : null,
              'confirmNotDuplicate': _notDuplicate,
            }),
            'أُضيفت الأسهم المستلمة إلى المحفظة',
          );
          // The server answers a likely duplicate on this field: ask before adding shares that may already be recorded.
          if (mounted && errors.containsKey('confirmNotDuplicate')) setState(() => _askDuplicate = true);
        },
        children: [
          FormSection(child: Notice(text: context.t('تُضاف {0} سهم بتكلفة {1} (السعر × الكمية + الرسوم والضرائب الفعلية)، مدفوعة من المبلغ المحجوز للطلب — مرة واحدة فقط.', [q4(widget.allocation['quantity']), moneyLabel(context, _m(widget.allocation, 'cost'))]))),
          FormSection(child: PickDate(label: context.t('تاريخ الإيداع في حسابك'), value: _date, error: err('deliveredOn'), onChanged: (d) => setState(() => _date = d))),
          FormSection(
            child: ChoiceGroup(label: context.t('السهم في المحفظة'), error: err('assetId'), children: [
              ChoicePill(label: context.t('سهم جديد في المحفظة'), selected: _asset == null, onTap: () => setState(() => _asset = null)),
              for (final x in _assets) ChoicePill(label: '${x.text('name')}${x['symbol'] != null ? ' (${x.text('symbol')})' : ''}', selected: _asset == x.intOrNull('id'), onTap: () => setState(() => _asset = x.intOrNull('id'))),
            ]),
          ),
          if (_asset == null) ...[
            FormSection(child: MallyTextField(label: context.t('اسم السهم'), controller: _name, maxLength: 120, error: err('newAssetName'), onChanged: (_) => touch())),
            FormSection(child: MallyTextField(label: context.t('الرمز'), controller: _symbol, ltr: true, error: err('newAssetSymbol'), onChanged: (_) => touch())),
          ],
          if (_askDuplicate || _notDuplicate)
            FormSection(
              child: ToggleRow(
                title: context.t('راجعت عمليات الشراء المسجلة، وهذه أسهم أخرى غير المسجلة'),
                subtitle: context.t('إن كانت مسجلة بالفعل فاستخدم «ربط بعملية مسجلة» بدلاً من الإضافة حتى لا تتكرر الأسهم.'),
                value: _notDuplicate,
                onChanged: (v) => setState(() => (_notDuplicate = v, errors = const {}, formError = null)),
              ),
            ),
        ],
      );
}

/// History: link a purchase already in your records as this allocation's delivery (no new shares, no new cash).
class LinkPurchaseScreen extends StatefulWidget {
  const LinkPurchaseScreen({super.key, required this.d, required this.allocation});

  final Json d;
  final Json allocation;

  @override
  State<LinkPurchaseScreen> createState() => _LinkPurchaseScreenState();
}

class _LinkPurchaseScreenState extends State<LinkPurchaseScreen> with FormStateKit {
  late final List<Json> _usable = [
    for (final c in widget.d.list('candidates'))
      if (!c.flag('linked') && Decimal.parse(c.text('quantity', '0')) == Decimal.parse(widget.allocation.text('quantity', '0'))) c,
  ];
  late int? _tx = _usable.firstOrNull?.intOrNull('transactionId');

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('ربط بعملية شراء مسجلة'),
        saveLabel: context.t('ربط'),
        phase: phase,
        dirty: true,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_tx == null) 'transactionId': 'اختر عملية الشراء'})) return;
          submit(() => Repos.of(context).parity.invest.allocationStep(widget.allocation.intOr('id'), 'link', {'transactionId': _tx}), 'تم ربط عملية الشراء المسجلة');
        },
        children: [
          FormSection(child: Notice(text: context.t('لأسهم هذا الاكتتاب المسجلة من قبل كعملية شراء: يُربط بها التخصيص دون إضافة أسهم أو نقدية. متاح فقط لطلب لم يُسجَّل له دفع هنا.'))),
          FormSection(
            child: _usable.isEmpty
                ? Text(context.t('لا توجد عملية شراء غير مرتبطة بنفس الكمية ({0} سهم) في محفظة الطلب منذ تاريخ الطلب.', [q4(widget.allocation['quantity'])]), style: TextStyle(color: context.palette.textMuted))
                : ChoiceGroup(label: context.t('عملية الشراء'), error: err('transactionId'), children: [
                    for (final c in _usable)
                      ChoicePill(
                        label: '${_day(context, c['tradeDate'])} — ${c.text('assetName')}: ${q4(c['quantity'])} × ${q4(c['unitPrice'])} = ${moneyLabel(context, _m(c, 'netAmount'))}',
                        selected: _tx == c.intOrNull('transactionId'),
                        onTap: () => setState(() => _tx = c.intOrNull('transactionId')),
                      ),
                  ]),
          ),
        ],
      );
}

// ---------------------------------------------------------------- offering: phase and entitlement

class OfferingPhaseScreen extends StatefulWidget {
  const OfferingPhaseScreen({super.key, required this.offering});

  final Json offering;

  @override
  State<OfferingPhaseScreen> createState() => _OfferingPhaseScreenState();
}

class _OfferingPhaseScreenState extends State<OfferingPhaseScreen> with FormStateKit {
  late String _phase = widget.offering.text('phase', 'scheduled');
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('مرحلة الطرح'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_phase == 'cancelled' && _reason.text.trim().isEmpty) 'reason': 'اكتب سبب الإلغاء كما في الإعلان'})) return;
          submit(() => Repos.of(context).parity.invest.offeringPhase(widget.offering.intOr('id'), _phase, _phase == 'cancelled' ? _reason.text.trim() : null), 'تم تحديث المرحلة');
        },
        children: [
          FormSection(child: Notice(text: context.t('كما أُعلن رسمياً. «ملغى» يتطلب السبب.'))),
          FormSection(
            child: ChoiceGroup(label: context.t('المرحلة'), children: [
              for (final ph in const ['scheduled', 'allocation_announced', 'listed', 'cancelled']) ChoicePill(label: _l(context, 'OFFERING_PHASE_LABELS', ph), selected: _phase == ph, onTap: () => setState(() => (_phase = ph, dirty = true))),
            ]),
          ),
          if (_phase == 'cancelled') FormSection(child: MallyTextField(label: context.t('سبب الإلغاء'), controller: _reason, maxLength: 300, error: err('reason'), onChanged: (_) => touch())),
        ],
      );
}

/// Your entitlement from a rights offering: theoretical (your records at the entitlement date) or confirmed (your broker's statement).
class EntitlementFormScreen extends StatefulWidget {
  const EntitlementFormScreen({super.key, required this.offeringId, required this.row});

  final int offeringId;
  final Json row;

  @override
  State<EntitlementFormScreen> createState() => _EntitlementFormScreenState();
}

class _EntitlementFormScreenState extends State<EntitlementFormScreen> with FormStateKit {
  late final bool _canTheory = widget.row.text('status') == 'theoretical' && widget.row['result'] is Json;
  late String _mode = _canTheory ? 'theoretical' : 'confirmed';
  final _qty = TextEditingController();

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row.objOr('result');
    return FormPage(
      title: context.t('أحقيتك في «{0}»', [widget.row.text('assetName')]),
      saveLabel: context.t('تسجيل الحق'),
      phase: phase,
      dirty: true,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({if (_mode == 'confirmed' && !decimalOk(_qty.text)) 'eligibleQuantity': 'عدد الأسهم المستحقة رقم موجب بحد أقصى 4 منازل عشرية'})) return;
        submit(
          () => Repos.of(context).parity.invest.recordEntitlement(widget.offeringId, {'assetId': widget.row.intOr('assetId'), 'eligibleQuantity': _mode == 'theoretical' ? r.text('held') : _qty.text.trim(), 'eligibility': _mode}),
          'تم تسجيل حق الاكتتاب',
        );
      },
      children: [
        FormSection(
          child: Notice(
            text: widget.row['entitlementDate'] != null ? context.t('الأسهم المستحقة هي رصيدك في نهاية {0} — وليس رصيدك الحالي.', [_day(context, widget.row['entitlementDate'])]) : context.t('تاريخ الاستحقاق غير محدد في الشروط.'),
          ),
        ),
        FormSection(
          child: ChoiceGroup(label: context.t('مصدر عدد الأسهم المستحقة'), children: [
            if (_canTheory) ChoicePill(label: context.t('من سجلاتي (نظري)'), selected: _mode == 'theoretical', onTap: () => setState(() => _mode = 'theoretical')),
            ChoicePill(label: context.t('من كشف السمسار (مؤكد)'), selected: _mode == 'confirmed', onTap: () => setState(() => _mode = 'confirmed')),
          ]),
        ),
        FormSection(
          child: _mode == 'theoretical'
              ? Text('${context.t('رصيدك المسجل:')} ${q4(r['held'])} ${context.t('سهم ← حق في')} ${q4(r['entitled'])} ${context.t('سهم.')}')
              : MallyTextField(label: context.t('عدد الأسهم المستحقة كما في الكشف'), controller: _qty, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('eligibleQuantity'), onChanged: (_) => touch()),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- rights positions

/// A rights entitlement: what you were entitled to, exercised, sold, let expire and what is left.
class RightsPositionCard extends StatelessWidget {
  const RightsPositionCard({super.key, required this.v});

  final Json v;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.invest;
    final a = v.objOr('action');
    final pos = v.objOr('position');
    final id = a.intOr('id');
    final entitled = Decimal.parse(pos.text('entitled', '0')) + Decimal.parse(pos.text('adjustments', '0'));
    final actions = <(String, VoidCallback)>[
      if (a['offeringId'] != null && v.flag('canExercise')) ('اكتتب بالحقوق', () => openForm(context, ApplicationFormScreen(offeringId: a.intOr('offeringId')))),
      if (v.flag('canSell')) ('بيع حقوق', () => openForm(context, SellRightsScreen(v: v))),
      if (v.flag('canExpire'))
        (
          'تسجيل الانتهاء',
          () => openForm(
                context,
                _StepForm(
                  title: 'انتهاء الحقوق دون استخدام',
                  notice: context.t('تُسجَّل {0} حق متبقية كمنتهية (مرة واحدة، بعد نهاية فترة الاكتتاب والتداول). لا أثر نقدي.', [q4(pos['remaining'])]),
                  fields: const [_Field('date', 'تاريخ الانتهاء', _Kind.date)],
                  done: 'سُجلت الحقوق المتبقية منتهية',
                  send: (val, _) => repo.rightsStep(id, 'expire', val),
                ),
              ),
        ),
      if (a.text('status') != 'cancelled') ...[
        (
          'تأكيد الأحقية',
          () => openForm(
                context,
                _StepForm(
                  title: 'تأكيد الأحقية من كشف السمسار',
                  notice: 'عدد الأسهم المستحقة كما في كشف حسابك أو إشعار الشركة. لا يزيد عن رصيدك المسجل في تاريخ الاستحقاق ولا يقل عما استُخدم.',
                  fields: [_Field('eligibleQuantity', 'الأسهم المستحقة', _Kind.qty, initial: q4(a['eligibleQuantity']))],
                  saveLabel: 'حفظ',
                  done: 'تم تأكيد الأحقية',
                  send: (val, _) => repo.rightsStep(id, 'eligibility', val),
                ),
              ),
        ),
        (
          'تعديل رسمي',
          () => openForm(
                context,
                _StepForm(
                  title: 'تعديل رسمي للحقوق',
                  notice: 'زيادة (+) أو خفض (−) بموجب تصحيح رسمي من الشركة أو مصر للمقاصة، مع السبب. لا يقل الرصيد عما استُخدم.',
                  fields: const [_Field('date', 'التاريخ', _Kind.date), _Field('quantity', 'التعديل (+ / −)', _Kind.signedQty), _Field('reason', 'السبب', _Kind.text)],
                  done: 'تم تسجيل التعديل',
                  send: (val, _) => repo.rightsStep(id, 'adjust', val),
                ),
              ),
        ),
        ('شروط التداول', () => openForm(context, RightsTermsScreen(v: v))),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${a.text('assetName')}${a['symbol'] != null ? ' · ${a.text('symbol')}' : ''}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            ToneBadge(label: _l(context, 'ELIGIBILITY_STATUS_LABELS', a.str('eligibilityStatus')), tone: Tone.neutral),
            if (a.text('status') == 'cancelled') ...[const SizedBox(width: 4), ToneBadge(label: context.t('ملغى'), tone: Tone.neutral)],
          ]),
          Text(
            '${a.text('portfolioName')} · ${context.t('{0} لكل {1}', [q4(a['ratioNew']), q4(a['ratioBase'])])} ${context.t('بسعر')} ${a['subscriptionPrice'] == null ? '—' : q4(a['subscriptionPrice'])} ${context.t('· حتى {0}', [_day(context, a['subscriptionEnd'])])}',
            style: TextStyle(fontSize: 11.5, color: p.textMuted),
          ),
          const SizedBox(height: 8),
          FigureCard(children: [
            FigureRow(label: context.t('الأحقية'), hint: Decimal.parse(pos.text('adjustments', '0')) == Decimal.zero ? context.t('عن {0} سهم', [q4(a['eligibleQuantity'])]) : context.t('تعديل {0}', [q4(pos['adjustments'])]), value: Text(q4(entitled.toString()))),
            FigureRow(label: context.t('مكتتب بها'), hint: Decimal.parse(pos.text('pendingExercise', '0')) > Decimal.zero ? context.t('{0} بطلب لم يُستلم', [q4(pos['pendingExercise'])]) : null, value: Text(q4(pos['exercised']))),
            FigureRow(label: context.t('مباعة'), value: Text(q4(pos['sold']))),
            FigureRow(label: context.t('منتهية'), value: Text(q4(pos['expired']))),
            FigureRow(label: context.t('متبقية'), strong: true, value: Text(q4(pos['remaining']))),
            FigureRow(label: context.t('حصيلة البيع'), value: SignedMoney(_m(pos, 'saleProceeds'))),
            FigureRow(label: context.t('تكلفة الاكتتاب بكل الحقوق'), hint: context.t('الأحقية × سعر الاكتتاب'), value: pos['estimatedCost'] == null ? const Text('—') : SignedMoney(_m(pos, 'estimatedCost'))),
            FigureRow(label: context.t('التكلفة المدفوعة فعلاً'), hint: context.t('عمليات الشراء المسجلة للاكتتاب'), value: SignedMoney(_m(pos, 'actualCost'))),
          ]),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final (label, onTap) in actions) ActionChip(label: Text(context.t(label)), onPressed: onTap)]),
          ],
          if (v.list('movements').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(context.t('الحركات ({0})', [v.list('movements').length]), style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong)),
            for (final mv in v.list('movements'))
              Opacity(
                opacity: mv['voidedAt'] != null ? 0.6 : 1,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${_l(context, 'RIGHTS_MOVEMENT_LABELS', mv.text('kind'))} ${q4(mv['quantity'])}', style: TextStyle(decoration: mv['voidedAt'] != null ? TextDecoration.lineThrough : null)),
                  subtitle: Text(
                    [
                      _day(context, mv['movementDate']),
                      if (mv['net'] != null) moneyLabel(context, _m(mv, 'net')),
                      if (mv['reason'] != null) mv.text('reason'),
                      if (mv['voidedAt'] != null) context.t('ملغاة: {0}', [mv.text('voidReason')]),
                    ].join(' · '),
                  ),
                  trailing: mv['applicationId'] != null
                      ? TextButton(onPressed: () => pushPage(context, ApplicationScreen(id: mv.intOr('applicationId'))), child: Text(context.t('الطلب')))
                      : mv['voidedAt'] == null
                          ? IconButton(
                              tooltip: context.t('تراجع'),
                              icon: const Icon(LucideIcons.undo2, size: 18),
                              onPressed: () async {
                                final r = await askReason(context, title: context.t('التراجع عن الحركة'), message: context.t('بيع أو شراء: تُعكس العملية وتبقى في السجل مع السبب. انتهاء أو تعديل: يُلغى ويبقى في السجل.'), confirmLabel: context.t('تراجع'));
                                if (r != null && r.isNotEmpty && context.mounted) await runAction(context, () => repo.voidRightsMovement(mv.intOr('id'), r), 'تم');
                              },
                            )
                          : null,
                ),
              ),
          ],
        ]),
      ),
    );
  }
}

class SellRightsScreen extends StatelessWidget {
  const SellRightsScreen({super.key, required this.v});

  final Json v;

  @override
  Widget build(BuildContext context) {
    final a = v.objOr('action');
    return _StepForm(
      title: 'بيع حقوق اكتتاب',
      notice: context.t('المتبقي {0} حق{1}. الحقوق الممنوحة لا تكلفة لها: صافي البيع ربح محقق، ويضاف إلى نقدية المحفظة.', [q4(v.objOr('position')['remaining']), a['rightsTradingEnd'] != null ? context.t(' — التداول حتى {0}', [_day(context, a['rightsTradingEnd'])]) : '']),
      fields: [
        const _Field('date', 'تاريخ البيع', _Kind.date),
        _Field('quantity', 'عدد الحقوق', _Kind.qty, initial: q4(v.objOr('position')['remaining'])),
        const _Field('unitPrice', 'سعر بيع الحق', _Kind.price),
        const _Field('fees', 'رسوم', _Kind.optionalMoney),
        const _Field('taxes', 'ضرائب', _Kind.optionalMoney),
        const _Field('reference', 'مرجع العملية', _Kind.optionalText),
      ],
      done: 'تم تسجيل بيع الحقوق',
      send: (val, _) => Repos.of(context).parity.invest.rightsStep(a.intOr('id'), 'sell', val),
    );
  }
}

class RightsTermsScreen extends StatefulWidget {
  const RightsTermsScreen({super.key, required this.v});

  final Json v;

  @override
  State<RightsTermsScreen> createState() => _RightsTermsScreenState();
}

class _RightsTermsScreenState extends State<RightsTermsScreen> with FormStateKit {
  late final Json _a = widget.v.objOr('action');
  late bool? _tradable = _a['rightsTradable'] as bool?;
  late final _symbol = TextEditingController(text: _a.str('rightsSymbol') ?? '');
  late DateTime? _start = _a['rightsTradingStart'] == null ? null : parseDay(_a.text('rightsTradingStart'));
  late DateTime? _end = _a['rightsTradingEnd'] == null ? null : parseDay(_a.text('rightsTradingEnd'));

  @override
  void dispose() {
    _symbol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('شروط تداول الحقوق'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_start != null && _end != null && _end!.isBefore(_start!)) 'rightsTradingEnd': 'نهاية تداول الحقوق بعد بدايته'})) return;
          submit(
            () => Repos.of(context).parity.invest.rightsTerms(_a.intOr('id'), {
              'rightsTradable': _tradable,
              'rightsSymbol': _opt(_symbol)?.toUpperCase(),
              'rightsTradingStart': _start == null ? null : isoDay(_start!),
              'rightsTradingEnd': _end == null ? null : isoDay(_end!),
            }),
            'تم حفظ شروط التداول',
          );
        },
        children: [
          FormSection(child: Notice(text: context.t('كما في الإعلان. بدونها لا نفترض أن الحقوق قابلة للتداول أو مدة تداولها.'))),
          FormSection(
            child: ChoiceGroup(label: context.t('قابلة للتداول؟'), children: [
              for (final (v, l) in const [(null, 'غير معروف'), (true, 'نعم'), (false, 'لا')]) ChoicePill(label: context.t(l), selected: _tradable == v, onTap: () => setState(() => (_tradable = v, dirty = true))),
            ]),
          ),
          FormSection(child: MallyTextField(label: context.t('رمز الحق'), controller: _symbol, ltr: true, error: err('rightsSymbol'), onChanged: (_) => touch())),
          FormSection(child: OptionalDateChoice(label: context.t('بداية التداول'), value: _start, error: err('rightsTradingStart'), onChanged: (d) => setState(() => (_start = d, dirty = true)))),
          FormSection(child: OptionalDateChoice(label: context.t('نهاية التداول'), value: _end, error: err('rightsTradingEnd'), onChanged: (d) => setState(() => (_end = d, dirty = true)))),
        ],
      );
}

/// One application in a list.
class ApplicationRow extends StatelessWidget {
  const ApplicationRow({super.key, required this.a, this.showCompany = true});

  final Json a;
  final bool showCompany;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => pushPage(context, ApplicationScreen(id: a.intOr('id'))),
        child: FigureRow(
          label: showCompany ? '${a.text('companyName')}${a['symbol'] != null ? ' · ${a.text('symbol')}' : ''}' : _day(context, a['applicationDate']),
          hint: [
            if (showCompany) _day(context, a['applicationDate']),
            context.t('{0} سهم', [q4(a['requestedQuantity'])]),
            a.text('portfolioName'),
            _l(context, 'APPLICATION_STATE_LABELS', a.str('state')),
          ].join(' · '),
          value: SignedMoney(_m(a, 'grossAmount')),
        ),
      );
}
