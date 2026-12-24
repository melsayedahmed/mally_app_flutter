import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/account/account_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';

/// «الاشتراك والخطة» (web SubscriptionPage): your plan and until when, each
/// limit with what you used, the free trial, and a subscription request —
/// the period, how you paid and a proof the team reviews. Prices, discounts
/// and fees are the server's; the app never decides them.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.account;
    return PlanningScaffold(
      title: context.t('الاشتراك والخطة'),
      body: ServerView<BillingOverview>(
        load: repo.billing,
        builder: (context, b, _) {
          final p = context.palette;
          final pending = b.requests.where((r) => r.status == 'pending').toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(b.isPro ? LucideIcons.crown : LucideIcons.user, color: b.isPro ? p.warning : p.textMuted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(context.t(b.isPro ? 'الخطة الاحترافية' : 'الخطة المجانية'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
                  if (b.onTrial) ToneBadge(label: context.t('فترة تجريبية'), tone: Tone.brand),
                  if (b.inGrace) ToneBadge(label: context.t('فترة سماح'), tone: Tone.warn),
                ]),
                if (b.proUntil != null) ...[const SizedBox(height: 6), Text(context.t('سارية حتى {0}', [context.longDate(b.proUntil!)]), style: TextStyle(fontSize: 13, color: p.textMuted))],
              ]),
            ),
            PageHeading(context.t('الحدود والاستخدام')),
            GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                for (final e in b.limits.entries) ...[
                  Row(children: [
                    Expanded(child: Text(context.t(planLimitLabels[e.key] ?? e.key), style: TextStyle(fontSize: 13, color: p.text))),
                    Text(
                      switch (e.value) {
                        null => context.t('{0} · بلا حد', [b.usage[e.key] ?? 0]),
                        0 => context.t('لمشتركي Pro'),
                        final limit => '${b.usage[e.key] ?? 0} / $limit',
                      },
                      // Only «2 / 5» reads left to right; words keep the page's direction.
                      textDirection: (e.value ?? 0) > 0 ? TextDirection.ltr : null,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textStrong),
                    ),
                  ]),
                  if (e.value != null && e.value! > 0) ...[
                    const SizedBox(height: 5),
                    UsageBar(fraction: ((b.usage[e.key] ?? 0) / e.value!).clamp(0, 1).toDouble(), color: (b.usage[e.key] ?? 0) >= e.value! ? p.expense : p.brandText),
                  ],
                  const SizedBox(height: 10),
                ],
              ]),
            ),
            if (!b.isPro && b.trialAvailable) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                label: context.t('ابدأ تجربة مجانية {0} أيام', [b.trialDays]),
                icon: LucideIcons.sparkles,
                onPressed: () async {
                  if (!await confirmAction(context, title: context.t('التجربة المجانية'), message: context.t('تحصل على مزايا الخطة الاحترافية {0} أيام، مرة واحدة لكل حساب، بدون دفع.', [b.trialDays]), confirmLabel: context.t('ابدأ'), destructive: false)) return;
                  if (context.mounted) await runAction(context, repo.startTrial, 'بدأت التجربة المجانية');
                },
              ),
            ],
            if (b.prices.isNotEmpty) ...[
              PageHeading(context.t('الاشتراك في الخطة الاحترافية')),
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  for (final e in b.prices.entries) KeyValue(context.t(billingPeriodLabels[e.key] ?? e.key), SignedMoney(e.value)),
                ]),
              ),
              const SizedBox(height: 12),
              if (pending.isEmpty)
                PrimaryButton(label: context.t('طلب اشتراك'), icon: LucideIcons.send, onPressed: () => openForm(context, PaymentRequestScreen(billing: b)))
              else
                InfoCard(text: context.t('لديك طلب قيد المراجعة. يمكنك إلغاؤه وإرسال طلب جديد.'), icon: LucideIcons.hourglass),
            ],
            if (b.requests.isNotEmpty) ...[
              PageHeading(context.t('طلبات الاشتراك')),
              for (final r in b.requests) ...[
                GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(r.reference, textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                      ToneBadge(label: context.t(paymentStatusLabels[r.status] ?? r.status), tone: switch (r.status) { 'approved' => Tone.good, 'rejected' => Tone.bad, 'pending' => Tone.warn, _ => Tone.neutral }),
                    ]),
                    const SizedBox(height: 6),
                    KeyValue(context.t('المدة'), Text(context.t(billingPeriodLabels[r.billingPeriod] ?? r.billingPeriod))),
                    KeyValue(context.t('طريقة الدفع'), Text(context.t(paymentMethodLabels[r.method] ?? r.method))),
                    KeyValue(context.t('المبلغ'), SignedMoney(r.amount)),
                    if (r.createdAt != null) KeyValue(context.t('التاريخ'), Text(context.longDate(r.createdAt!))),
                    if (r.reason != null) Text(context.t('سبب الرفض: {0}', [r.reason!]), style: TextStyle(fontSize: 12.5, color: p.expense)),
                    if (r.status == 'pending')
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: () async {
                            if (!await confirmAction(context, title: context.t('إلغاء الطلب'), message: context.t('يُلغى الطلب ولا يُراجع.'), confirmLabel: context.t('إلغاء الطلب'))) return;
                            if (context.mounted) await runAction(context, () => repo.cancelPayment(r.id), 'تم إلغاء الطلب');
                          },
                          child: Text(context.t('إلغاء الطلب'), style: TextStyle(color: p.expense)),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ]);
        },
      ),
    );
  }
}

/// A subscription request: the period and method, a coupon (the price is
/// quoted by the server), the payer's reference and the payment proof.
class PaymentRequestScreen extends StatefulWidget {
  const PaymentRequestScreen({super.key, required this.billing});

  final BillingOverview billing;

  @override
  State<PaymentRequestScreen> createState() => _PaymentRequestScreenState();
}

class _PaymentRequestScreenState extends State<PaymentRequestScreen> with FormStateKit {
  String _period = 'monthly';
  String? _method;
  final _coupon = TextEditingController();
  final _reference = TextEditingController();
  PickedFile? _proof;
  BillingQuote? _quote;
  String? _quoteError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requote());
  }

  @override
  void dispose() {
    _coupon.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _requote() async {
    try {
      final q = await Repos.of(context).parity.account.quote(_period, coupon: _coupon.text.trim().isEmpty ? null : _coupon.text.trim());
      if (mounted) setState(() => (_quote = q, _quoteError = null));
    } on WriteFailure catch (e) {
      if (mounted) setState(() => (_quote = null, _quoteError = e.fields['couponCode'] ?? e.message));
    }
  }

  Future<void> _pickProof() async {
    try {
      final f = await FileActions.instance.pick(types: const ['image/png', 'image/jpeg', 'image/webp', 'application/pdf'], maxSide: 2000, maxBytes: 2900 * 1024);
      if (f != null && mounted) {
        if (f.bytes.length > 3 * 1024 * 1024) return showProblem(context, context.t('الملف كبير — 3 ميجابايت على الأكثر'));
        setState(() => (_proof = f, dirty = true));
      }
    } on FileActionFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final b = widget.billing;
    final method = b.methods.where((m) => m.method == _method).firstOrNull;
    return FormPage(
      title: context.t('طلب اشتراك'),
      saveLabel: context.t('إرسال الطلب'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({if (_method == null) 'method': 'اختر طريقة الدفع'})) return;
        final proof = _proof;
        submit(
          () => Repos.of(context).parity.account.submitPayment(
                period: _period,
                method: _method!,
                coupon: _coupon.text.trim().isEmpty ? null : _coupon.text.trim(),
                payerReference: _reference.text.trim().isEmpty ? null : _reference.text.trim(),
                proof: proof == null ? null : (type: proof.mimeType, bytes: proof.bytes),
              ),
          'تم إرسال طلب الاشتراك — سيُراجع ويُفعّل بعد التأكد من الدفع',
        );
      },
      children: [
        ChoiceGroup(label: context.t('المدة'), children: [
          for (final e in b.prices.entries) ChoicePill(label: '${context.t(billingPeriodLabels[e.key] ?? e.key)} · ${moneyLabel(context, e.value)}', selected: _period == e.key, onTap: () {
                setState(() => _period = e.key);
                _requote();
              }),
        ]),
        FormSection(
          child: MallyTextField(
            label: context.t('كوبون الخصم (اختياري)'),
            controller: _coupon,
            ltr: true,
            error: err('couponCode'),
            onChanged: (_) => touch(),
            trailing: TextButton(onPressed: _requote, child: Text(context.t('تطبيق'))),
          ),
        ),
        if (_quote != null)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                KeyValue(context.t('السعر'), SignedMoney(_quote!.listPrice)),
                if (_quote!.discount.isPositive) KeyValue(context.t('الخصم'), SignedMoney(-_quote!.discount)),
                if (_quote!.fee.isPositive) KeyValue(context.t('رسوم'), SignedMoney(_quote!.fee)),
                KeyValue(context.t('المطلوب دفعه'), SignedMoney(_quote!.payable)),
              ]),
            ),
          ),
        if (_quoteError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t(_quoteError!), style: TextStyle(fontSize: 12.5, color: p.expense))),
        FormSection(
          child: ChoiceGroup(label: context.t('طريقة الدفع'), error: err('method'), children: [
            for (final m in b.methods) ChoicePill(label: context.t(paymentMethodLabels[m.method] ?? m.method), selected: _method == m.method, onTap: () => setState(() => (_method = m.method, dirty = true))),
          ]),
        ),
        if (method != null)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('حوّل المبلغ إلى:'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                Row(children: [
                  Expanded(child: SelectableText(method.account, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                  IconButton(tooltip: context.t('نسخ'), icon: const Icon(LucideIcons.copy, size: 18), onPressed: () => copyText(context, method.account)),
                ]),
                if (method.instructions.isNotEmpty) Text(method.instructions, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                if (method.link != null) TextButton.icon(onPressed: () => openExternal(context, method.link!), icon: const Icon(LucideIcons.externalLink, size: 16), label: Text(context.t('فتح رابط الدفع'))),
              ]),
            ),
          ),
        FormSection(child: MallyTextField(label: context.t('رقم العملية أو اسم المحوِّل (اختياري)'), controller: _reference, maxLength: 80, error: err('payerReference'), onChanged: (_) => touch())),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(_proof == null ? LucideIcons.paperclip : LucideIcons.fileCheck, color: _proof == null ? p.textFaint : p.income),
              const SizedBox(width: 10),
              Expanded(child: Text(_proof?.name ?? context.t('إثبات الدفع (صورة أو PDF) — اختياري'), style: TextStyle(fontSize: 13, color: p.text))),
              TextButton(onPressed: _pickProof, child: Text(context.t(_proof == null ? 'اختيار' : 'تغيير'))),
            ]),
          ),
        ),
        if (err('proof') != null) Text(err('proof')!, style: TextStyle(fontSize: 12.5, color: p.expense)),
      ],
    );
  }
}
