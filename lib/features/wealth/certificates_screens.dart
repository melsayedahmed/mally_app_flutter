import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../data/wealth/wealth_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../payday/payday_forms.dart' show PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import 'kit.dart';

Tone certificateTone(String status) => switch (status) { 'near_maturity' => Tone.warn, 'matured' => Tone.bad, 'redeemed' => Tone.neutral, _ => Tone.good };

/// «الشهادات والودائع» (web CertificatesPage): the principal held, the returns
/// (received and still expected), each certificate's rate, payout frequency
/// and maturity, and the returns due soon.
class CertificatesScreen extends StatelessWidget {
  const CertificatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الشهادات والودائع'),
      actions: [IconButton(tooltip: context.t('شهادة جديدة'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const CertificateFormScreen()))],
      body: ServerView<CertificatesOverview>(load: repos.wealth.certificates, builder: (context, o, _) => _Body(o: o)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.o});

  final CertificatesOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (o.certificates.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyCard(
          icon: LucideIcons.landmark,
          title: context.t('لا توجد شهادات بعد'),
          text: context.t('سجّل شهادة أو وديعة فيُحسب جدول عوائدها وموعد استحقاقها، وتُذكّرك بكل صرف.'),
          action: PrimaryButton(label: context.t('شهادة جديدة'), icon: LucideIcons.plus, onPressed: () => openForm(context, const CertificateFormScreen())),
        ),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      StatGrid(children: [
        StatTile(label: context.t('الأصل المحتفظ به'), hint: context.t('سارية: {0}', [o.activeCount]), child: SignedMoney(o.heldPrincipal)),
        StatTile(label: context.t('العائد السنوي'), child: SignedMoney(o.totalAnnualReturn)),
        StatTile(label: context.t('العوائد المستلمة'), child: SignedMoney(o.totalReceivedReturns)),
        StatTile(label: context.t('العوائد المتبقية'), child: SignedMoney(o.remainingReturns)),
      ]),
      if (o.nearMaturityCount > 0) ...[const SizedBox(height: 10), Notice(text: context.t('شهادات قرب الاستحقاق: {0}', [o.nearMaturityCount]), tone: Tone.warn, icon: LucideIcons.clock)],
      if (o.upcoming.isNotEmpty) ...[
        PageHeading(context.t('العوائد القادمة')),
        FigureCard(children: [
          for (final u in o.upcoming.take(6))
            InkWell(
              onTap: () => pushPage(context, CertificateScreen(id: u.certificateId)),
              child: FigureRow(
                label: context.t('شهادة {0}', [u.number]),
                hint: '${context.longDate(u.date)}${u.overdue ? ' · ${context.t('لم يُسجل استلامه')}' : ''}',
                value: SignedMoney(u.amount, style: TextStyle(color: u.overdue ? p.warning : null)),
              ),
            ),
        ]),
      ],
      PageHeading(context.t('شهاداتك')),
      for (final c in o.certificates) ...[
        GlassSurface(
          child: InkWell(
            onTap: () => pushPage(context, CertificateScreen(id: c.id)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  IconTile(icon: LucideIcons.landmark, background: p.brandSoft, foreground: p.brandText),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c.number}${c.bankName == null ? '' : ' · ${c.bankName}'}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                      Text('${c.currentRatePercent}% · ${context.t(certificateFrequencyLabels[c.payoutFrequency] ?? c.payoutFrequency)}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  SignedMoney(c.principal, style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  ToneBadge(label: context.t(certificateStatusLabels[c.status] ?? c.status), tone: certificateTone(c.status)),
                  ToneBadge(label: context.t('يستحق {0}', [context.longDate(c.maturityDate)]), tone: Tone.neutral),
                  if (c.nextReturn != null) ToneBadge(label: context.t('العائد القادم {0}', [context.shortDate(c.nextReturn!.date)]), tone: Tone.brand),
                ]),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      FootNote(context.t('الشهادة أصل لا مصروف: الأصل يبقى ضمن استثماراتك حتى الاسترداد، والعائد يُسجل دخلاً عند استلامه فقط.')),
    ]);
  }
}

/// One certificate: its terms, the full return schedule (receive / undo each), and redemption.
class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الشهادة'),
      body: ServerView<Certificate>(load: () => repos.wealth.certificate(id), builder: (context, c, _) => _Detail(c: c)),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.c});

  final Certificate c;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    final now = today();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${c.number}${c.bankName == null ? '' : ' · ${c.bankName}'}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong))),
            ToneBadge(label: context.t(certificateStatusLabels[c.status] ?? c.status), tone: certificateTone(c.status)),
          ]),
          const SizedBox(height: 10),
          SignedMoney(c.principal, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: p.textStrong)),
          Text(context.t('من {0} إلى {1} · {2} يوماً متبقية', [context.longDate(c.startDate), context.longDate(c.maturityDate), c.daysRemaining]), style: TextStyle(fontSize: 12, color: p.textFaint)),
        ]),
      ),
      const SizedBox(height: 12),
      FigureCard(children: [
        FigureRow(label: context.t('معدل العائد السنوي'), value: Text('${c.currentRatePercent}%')),
        FigureRow(label: context.t('دورية الصرف'), value: Text(context.t(certificateFrequencyLabels[c.payoutFrequency] ?? c.payoutFrequency))),
        FigureRow(label: context.t('العائد الدوري'), value: SignedMoney(c.periodicReturn)),
        FigureRow(label: context.t('العائد السنوي'), value: SignedMoney(c.annualReturn)),
        FigureRow(label: context.t('إجمالي العوائد حتى الاستحقاق'), value: SignedMoney(c.totalReturn)),
        FigureRow(label: context.t('المستلم'), hint: context.t('{0} عائد', [c.receivedCount]), value: SignedMoney(c.receivedTotal)),
        FigureRow(label: context.t('المتوقع'), hint: context.t('{0} عائد', [c.outstandingCount]), value: SignedMoney(c.outstandingTotal)),
        if (c.returnWalletName != null) FigureRow(label: context.t('محفظة استلام العائد'), value: Text(c.returnWalletName!)),
      ]),
      const SizedBox(height: 12),
      if (c.redeemedDate == null)
        OutlinedButton.icon(onPressed: () => openForm(context, RedeemFormScreen(certificate: c)), icon: const Icon(LucideIcons.arrowDownToLine, size: 18), label: Text(context.t('استرداد الأصل')))
      else
        Notice(
          text: context.t('تم الاسترداد في {0}', [context.longDate(c.redeemedDate!)]),
          tone: Tone.good,
          action: TextButton(
            onPressed: () async {
              if (await confirmAction(context, title: context.t('إلغاء الاسترداد'), message: context.t('يعود الأصل محتفظاً به، ويُلغى ما سُجل من الاسترداد.'), confirmLabel: context.t('إلغاء الاسترداد')) && context.mounted) {
                await runAction(context, () => repos.wealth.undoRedeem(c.id), 'تم إلغاء الاسترداد');
              }
            },
            child: Text(context.t('إلغاء الاسترداد')),
          ),
        ),
      PageHeading(context.t('جدول العوائد')),
      FigureCard(children: [
        for (final r in c.returns)
          FigureRow(
            label: context.t('العائد {0}', [r.sequence]),
            hint: r.status == 'received'
                ? context.t('استُلم {0}{1}', [context.longDate(r.receivedDate ?? r.dueDate), r.receiptMethod == 'no_wallet' ? ' · ${context.t('بدون محفظة')}' : (r.walletName == null ? '' : ' · ${r.walletName}')])
                : '${context.longDate(r.dueDate)}${!r.dueDate.isAfter(now) ? ' · ${context.t('مستحق')}' : ''}',
            value: Row(mainAxisSize: MainAxisSize.min, children: [
              SignedMoney(r.actualAmount ?? r.amount, style: TextStyle(color: r.status == 'received' ? p.income : (!r.dueDate.isAfter(now) ? p.warning : null))),
              if (r.status == 'received')
                IconButton(visualDensity: VisualDensity.compact, tooltip: context.t('إلغاء الاستلام'), icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted), onPressed: () => runAction(context, () => repos.wealth.undoReturn(c.id, r.id), 'تم إلغاء الاستلام'))
              else if (!r.dueDate.isAfter(now))
                IconButton(visualDensity: VisualDensity.compact, tooltip: context.t('تسجيل الاستلام'), icon: Icon(LucideIcons.circleCheck, size: 18, color: p.income), onPressed: () => openForm(context, ReceiveReturnFormScreen(certificate: c, ret: r))),
            ]),
          ),
      ]),
    ]);
  }
}

class CertificateFormScreen extends StatefulWidget {
  const CertificateFormScreen({super.key});

  @override
  State<CertificateFormScreen> createState() => _CertificateFormScreenState();
}

class _CertificateFormScreenState extends State<CertificateFormScreen> with FormStateKit {
  final _number = TextEditingController();
  final _bank = TextEditingController();
  final _principal = TextEditingController();
  final _rate = TextEditingController();
  String _frequency = 'quarterly';
  int _years = 3;
  late DateTime _maturity = DateTime(today().year + 3, today().month, today().day);
  int? _walletId;
  int? _returnWalletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    for (final c in [_number, _bank, _principal, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('شهادة جديدة'),
        saveLabel: context.t('إضافة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final found = {
            if (_number.text.trim().isEmpty) 'certificateNumber': 'هذا الحقل مطلوب',
            if (!amountOk(_principal.text)) 'principal': 'أدخل مبلغاً صحيحاً',
            if (!decimalOk(_rate.text)) 'annualRatePercent': 'أدخل نسبة صحيحة',
          };
          if (invalid(found)) return;
          submit(
            () => Repos.of(context).wealth.createCertificate({
              'certificateNumber': _number.text.trim(),
              'bankName': _bank.text.trim(),
              'principal': _principal.text.trim(),
              'annualRatePercent': _rate.text.trim(),
              'maturityDate': isoDay(_maturity),
              'durationYears': _years,
              'payoutFrequency': _frequency,
              'walletId': _walletId,
              'returnWalletId': _returnWalletId,
              'maturityWalletId': _returnWalletId,
            }),
            'تمت إضافة الشهادة',
          );
        },
        children: [
          MallyTextField(label: context.t('رقم الشهادة'), controller: _number, maxLength: 60, error: err('certificateNumber'), onChanged: (_) => touch()),
          FormSection(child: MallyTextField(label: context.t('البنك (اختياري)'), controller: _bank, maxLength: 80, onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('قيمة الشهادة'), controller: _principal, error: err('principal'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('معدل العائد السنوي %'), controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('annualRatePercent'), onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('دورية صرف العائد'), children: [
              for (final f in certificateFrequencies) ChoicePill(label: context.t(certificateFrequencyLabels[f]!), selected: _frequency == f, onTap: () => setState(() => _frequency = f)),
            ]),
          ),
          FormSection(
            child: ChoiceGroup(label: context.t('المدة'), error: err('durationYears'), children: [
              for (final y in const [1, 2, 3, 5, 7, 10])
                ChoicePill(
                  label: context.t('{0} سنة', [y]),
                  selected: _years == y,
                  onTap: () => setState(() {
                    _years = y;
                    _maturity = DateTime(today().year + y, today().month, today().day);
                  }),
                ),
            ]),
          ),
          FormSection(child: PickDate(label: context.t('تاريخ الاستحقاق'), value: _maturity, error: err('maturityDate'), onChanged: (d) => setState(() => _maturity = d))),
          FormSection(child: WalletChoice(label: context.t('دُفعت من محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'بدون', onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: WalletChoice(label: context.t('محفظة استلام العائد (اختياري)'), wallets: _wallets, value: _returnWalletId, noneLabel: 'بدون', onChanged: (v) => setState(() => _returnWalletId = v))),
          FormSection(child: Notice(text: context.t('دفع الشهادة من محفظة ينقل المال إلى استثماراتك ولا يُعد مصروفاً.'))),
        ],
      );
}

class ReceiveReturnFormScreen extends StatefulWidget {
  const ReceiveReturnFormScreen({super.key, required this.certificate, required this.ret});

  final Certificate certificate;
  final CertificateReturn ret;

  @override
  State<ReceiveReturnFormScreen> createState() => _ReceiveReturnFormScreenState();
}

class _ReceiveReturnFormScreenState extends State<ReceiveReturnFormScreen> with FormStateKit {
  late final _amount = TextEditingController(text: plainAmount(widget.ret.amount));
  late DateTime _on = widget.ret.dueDate.isAfter(today()) ? today() : widget.ret.dueDate;
  String _method = 'wallet';
  int? _walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل استلام العائد'),
        saveLabel: context.t('تسجيل'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_amount.text)) 'actualAmount': 'أدخل مبلغاً صحيحاً'})) return;
          submit(
            () => Repos.of(context).wealth.receiveReturn(widget.certificate.id, widget.ret.id, {
              'receiptMethod': _method,
              'receivedDate': isoDay(_on),
              if (_method == 'wallet' && _walletId != null) 'walletId': _walletId,
              'actualAmount': _amount.text.trim(),
            }),
            'تم تسجيل الاستلام',
          );
        },
        children: [
          MoneyField(label: context.t('المبلغ المستلم'), controller: _amount, error: err('actualAmount'), onChanged: (_) => touch()),
          FormSection(child: PickDate(label: context.t('تاريخ الاستلام'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(
            child: ChoiceGroup(label: context.t('طريقة الاستلام'), children: [
              ChoicePill(label: context.t('في محفظة (دخل)'), selected: _method == 'wallet', onTap: () => setState(() => _method = 'wallet')),
              ChoicePill(label: context.t('بدون محفظة'), selected: _method == 'no_wallet', onTap: () => setState(() => _method = 'no_wallet')),
            ]),
          ),
          if (_method == 'wallet') FormSection(child: WalletChoice(label: context.t('المحفظة (الافتراضية إن لم تختر)'), wallets: _wallets, value: _walletId, noneLabel: 'المحفظة المحددة للعائد', error: err('walletId'), onChanged: (v) => setState(() => _walletId = v))),
        ],
      );
}

class RedeemFormScreen extends StatefulWidget {
  const RedeemFormScreen({super.key, required this.certificate});

  final Certificate certificate;

  @override
  State<RedeemFormScreen> createState() => _RedeemFormScreenState();
}

class _RedeemFormScreenState extends State<RedeemFormScreen> with FormStateKit {
  late DateTime _on = widget.certificate.maturityDate.isAfter(today()) ? today() : widget.certificate.maturityDate;
  int? _walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('استرداد الأصل'),
        saveLabel: context.t('استرداد'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () => submit(() => Repos.of(context).wealth.redeem(widget.certificate.id, {'date': isoDay(_on), if (_walletId != null) 'walletId': _walletId}), 'تم الاسترداد'),
        children: [
          Text(context.t('يعود {0} إلى المحفظة: تحويل من استثماراتك، وليس دخلاً.', [moneyLabel(context, widget.certificate.principal)]), style: TextStyle(color: context.palette.textMuted, height: 1.5)),
          FormSection(child: PickDate(label: context.t('تاريخ الاسترداد'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: WalletChoice(label: context.t('المحفظة'), wallets: _wallets, value: _walletId, noneLabel: 'محفظة الاستحقاق المحددة', error: err('walletId'), onChanged: (v) => setState(() => _walletId = v))),
          if (!widget.certificate.maturityDate.isAfter(today())) const SizedBox() else FormSection(child: Notice(text: context.t('استرداد قبل الاستحقاق: قد يخصم البنك جزءاً من العائد حسب شروطه.'), tone: Tone.warn)),
        ],
      );
}
