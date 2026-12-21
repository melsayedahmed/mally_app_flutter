import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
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
                label: context.t('شهادة {0} · العائد {1}', [u.number, u.sequence]),
                hint: '${context.longDate(u.date)}${u.overdue ? ' · ${context.t('لم يُسجل استلامه')}' : ''}',
                value: Row(mainAxisSize: MainAxisSize.min, children: [
                  SignedMoney(u.amount, style: TextStyle(color: u.overdue ? p.warning : null)),
                  // «استلام» only once the return is due (today or overdue), as on the web.
                  if (!u.date.isAfter(today())) ...[
                    const SizedBox(width: 6),
                    _ReceiveButton(onPressed: () {
                      final c = o.certificates.where((c) => c.id == u.certificateId).firstOrNull;
                      if (c == null) return;
                      final ret = CertificateReturn(id: u.returnId, sequence: u.sequence, dueDate: u.date, amount: u.amount, status: 'expected', receivedDate: null, actualAmount: null, receiptMethod: null, walletName: null, destinationWalletId: u.destinationWalletId);
                      openForm(context, ReceiveReturnFormScreen(certificate: c, ret: ret));
                    }),
                  ],
                ]),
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
      OutlinedButton.icon(onPressed: () => openForm(context, CertificateFormScreen(editing: c)), icon: const Icon(LucideIcons.pencil, size: 18), label: Text(context.t('تعديل الشهادة'))),
      const SizedBox(height: 8),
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
                : unpaidAfterRedemption(r, c.redeemedDate)
                    ? '${context.longDate(r.dueDate)} · ${context.t('لا يُصرف — استرداد مبكر')}'
                    : '${context.longDate(r.dueDate)}${!r.dueDate.isAfter(now) ? ' · ${context.t('مستحق')}' : ''}',
            value: Row(mainAxisSize: MainAxisSize.min, children: [
              SignedMoney(r.actualAmount ?? r.amount, style: TextStyle(color: r.status == 'received' ? p.income : (!r.dueDate.isAfter(now) && !unpaidAfterRedemption(r, c.redeemedDate) ? p.warning : null))),
              const SizedBox(width: 6),
              if (r.status == 'received')
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.t('إلغاء الاستلام'),
                  icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted),
                  onPressed: () async {
                    final ok = await confirmAction(
                      context,
                      title: context.t('إلغاء الاستلام'),
                      message: context.t(r.receiptMethod == 'no_wallet' ? 'يعود العائد متوقعاً.' : 'يعود العائد متوقعاً ويُحذف الدخل المسجل له من المحفظة.'),
                      confirmLabel: context.t('إلغاء الاستلام'),
                    );
                    if (ok && context.mounted) await runAction(context, () => repos.wealth.undoReturn(c.id, r.id), 'تم إلغاء استلام العائد');
                  },
                )
              // «استلام» only once the return is due (today or overdue), as on the web.
              else if (!r.dueDate.isAfter(now))
                _ReceiveButton(exceptional: unpaidAfterRedemption(r, c.redeemedDate), onPressed: () => openForm(context, ReceiveReturnFormScreen(certificate: c, ret: r))),
            ]),
          ),
      ]),
    ]);
  }
}

class CertificateFormScreen extends StatefulWidget {
  const CertificateFormScreen({super.key, this.editing});

  /// A certificate being edited (web «تعديل الشهادة»); null: a new one.
  final Certificate? editing;

  @override
  State<CertificateFormScreen> createState() => _CertificateFormScreenState();
}

class _CertificateFormScreenState extends State<CertificateFormScreen> with FormStateKit {
  late final Certificate? _old = widget.editing;
  late final _number = TextEditingController(text: _old?.number ?? '');
  late final _bank = TextEditingController(text: _old?.bankName ?? '');
  late final _principal = TextEditingController(text: _old?.principal.formatAbs().replaceAll(',', '') ?? '');
  late final _rate = TextEditingController(text: _old?.currentRatePercent ?? '');
  late String _frequency = _old?.payoutFrequency ?? 'quarterly';
  late int _years = _old?.durationYears ?? 3;
  late DateTime _maturity = _old?.maturityDate ?? DateTime(today().year + 3, today().month, today().day);
  late int? _walletId = _old?.walletId;
  late int? _returnWalletId = _old?.returnWalletId;

  /// Only what changed, so an edit never re-sends what the server would refuse to change.
  Json _changes() {
    final o = _old!;
    return {
      if (_number.text.trim() != o.number) 'certificateNumber': _number.text.trim(),
      if (_bank.text.trim() != (o.bankName ?? '')) 'bankName': _bank.text.trim(),
      if (_principal.text.trim() != o.principal.formatAbs().replaceAll(',', '')) 'principal': _principal.text.trim(),
      if (o.rateType == 'fixed' && _rate.text.trim() != o.currentRatePercent) 'annualRatePercent': _rate.text.trim(),
      if (_frequency != o.payoutFrequency) 'payoutFrequency': _frequency,
      if (_years != o.durationYears) 'durationYears': _years,
      if (!DateUtils.isSameDay(_maturity, o.maturityDate)) 'maturityDate': isoDay(_maturity),
      if (_walletId != o.walletId) 'walletId': _walletId,
      if (_returnWalletId != o.returnWalletId) ...{'returnWalletId': _returnWalletId, 'maturityWalletId': _returnWalletId},
    };
  }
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
        title: context.t(_old == null ? 'شهادة جديدة' : 'تعديل الشهادة'),
        saveLabel: context.t(_old == null ? 'إضافة' : 'حفظ'),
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
          if (_old != null) {
            final changes = _changes();
            if (changes.isEmpty) return Navigator.of(context).pop();
            submit(() => Repos.of(context).wealth.updateCertificate(_old.id, changes), 'تم حفظ التعديلات');
            return;
          }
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
                    final from = _old?.startDate ?? today();
                    _maturity = DateTime(from.year + y, from.month, from.day);
                  }),
                ),
            ]),
          ),
          FormSection(child: PickDate(label: context.t('تاريخ الاستحقاق'), value: _maturity, error: err('maturityDate'), onChanged: (d) => setState(() => _maturity = d))),
          FormSection(child: WalletChoice(label: context.t('دُفعت من محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'بدون', onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: WalletChoice(label: context.t('محفظة استلام العائد (اختياري)'), wallets: _wallets, value: _returnWalletId, noneLabel: 'بدون', onChanged: (v) => setState(() => _returnWalletId = v))),
          if (_old == null) FormSection(child: Notice(text: context.t('دفع الشهادة من محفظة ينقل المال إلى استثماراتك ولا يُعد مصروفاً.'))),
          if (_old != null) FormSection(child: Notice(text: context.t('تغيير محفظة استلام العائد ينقل العوائد غير المستلمة فقط؛ العوائد المستلمة لا تتغير.'))),
        ],
      );
}

/// A return not received that will not be paid: due after an early redemption (web isUnpaidAfterRedemption).
bool unpaidAfterRedemption(CertificateReturn r, DateTime? redeemedDate) => r.status == 'expected' && redeemedDate != null && r.dueDate.isAfter(redeemedDate);

/// «استلام» on an expected return once it is due (the web's button); «استلام استثنائي» on one after an early redemption.
class _ReceiveButton extends StatelessWidget {
  const _ReceiveButton({required this.onPressed, this.exceptional = false});

  final VoidCallback onPressed;
  final bool exceptional;

  @override
  Widget build(BuildContext context) => exceptional
      ? TextButton(onPressed: onPressed, style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: Text(context.t('استلام استثنائي')))
      : FilledButton.tonal(onPressed: onPressed, style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 14)), child: Text(context.t('استلام')));
}

/// Record a scheduled return as received (web ReceiveReturnModal), choosing how for this return only: into a wallet
/// (income under «عائد شهادات») or without affecting any wallet. Two steps: the details, then a summary to confirm.
/// «استلام» is offered once a return is due (today or overdue).
class ReceiveReturnFormScreen extends StatefulWidget {
  const ReceiveReturnFormScreen({super.key, required this.certificate, required this.ret});

  final Certificate certificate;
  final CertificateReturn ret;

  @override
  State<ReceiveReturnFormScreen> createState() => _ReceiveReturnFormScreenState();
}

class _ReceiveReturnFormScreenState extends State<ReceiveReturnFormScreen> with FormStateKit {
  late final _amount = TextEditingController(text: plainAmount(widget.ret.amount));
  final _notes = TextEditingController();
  DateTime _on = today();
  String _method = 'wallet';
  // The return's planned wallet, else the certificate's return wallet, else the one it was paid from — chosen, never a silent default.
  late int? _walletId = widget.ret.destinationWalletId ?? widget.certificate.returnWalletId ?? widget.certificate.walletId;
  List<Wallet>? _wallets;
  bool _confirming = false;

  bool get _exceptional => unpaidAfterRedemption(widget.ret, widget.certificate.redeemedDate);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (!mounted) return;
      setState(() {
        _wallets = w;
        if (_walletId != null && !w.any((x) => x.id == _walletId)) _walletId = null;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? get _walletName => _wallets?.where((w) => w.id == _walletId).firstOrNull?.name;

  void _save() {
    if (!_confirming) {
      final found = {
        if (!amountOk(_amount.text)) 'actualAmount': 'أدخل مبلغاً صحيحاً',
        if (_method == 'wallet' && _walletId == null) 'walletId': 'اختر المحفظة التي استلمت فيها العائد',
        if (_on.isBefore(widget.certificate.startDate)) 'receivedDate': 'تاريخ الاستلام لا يمكن أن يسبق تاريخ إصدار الشهادة',
      };
      if (invalid(found)) return;
      setState(() => _confirming = true);
      return;
    }
    submit(
      () => Repos.of(context).wealth.receiveReturn(widget.certificate.id, widget.ret.id, {
        'receiptMethod': _method,
        'receivedDate': isoDay(_on),
        if (_method == 'wallet') 'walletId': _walletId,
        'actualAmount': _amount.text.trim(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      }),
      _method == 'wallet' ? 'تم استلام العائد وإضافته إلى المحفظة' : 'تم تسجيل استلام العائد بدون التأثير على المحفظة',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.certificate;
    final r = widget.ret;
    final toWallet = _method == 'wallet';
    return FormPage(
      title: context.t(_exceptional ? 'استلام استثنائي — العائد {0}' : 'استلام العائد {0}', [r.sequence]),
      saveLabel: context.t(_confirming ? 'تأكيد الاستلام' : 'متابعة'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: _save,
      children: [
        Text(context.t('شهادة {0} · المتوقع {1} بتاريخ {2}', [c.number, moneyLabel(context, r.amount), context.longDate(r.dueDate)]), style: TextStyle(color: p.textMuted, height: 1.5)),
        if (_exceptional)
          FormSection(child: Notice(text: context.t('استُرد أصل الشهادة في {0}، قبل موعد هذا العائد، فلا يُتوقع صرفه. سجّل استلامه فقط إن دفعه البنك فعلاً؛ يُسجَّل كأي عائد مستلم.', [context.longDate(c.redeemedDate!)]), tone: Tone.warn)),
        if (_confirming) ...[
          FormSection(
            child: FigureCard(children: [
              FigureRow(label: context.t('المبلغ المستلم'), value: Text(moneyLabel(context, Money.parse(_amount.text.trim())), style: const TextStyle(fontWeight: FontWeight.w800))),
              FigureRow(label: context.t('تاريخ الاستلام'), value: Text(context.longDate(_on))),
              FigureRow(label: context.t('طريقة الاستلام'), value: Text(context.t(toWallet ? 'إلى محفظة' : 'بدون محفظة'))),
              if (toWallet) FigureRow(label: context.t('المحفظة'), value: Text(_walletName ?? '—')),
            ]),
          ),
          FormSection(
            child: Text(
              toWallet
                  ? context.t('يُضاف {0} إلى «{1}» مرة واحدة ويُسجل دخلاً تحت «عائد شهادات». أصل الشهادة لا يتغير.', [moneyLabel(context, Money.parse(_amount.text.trim())), _walletName ?? context.t('المحفظة')])
                  : context.t('لن يُضاف أي مبلغ إلى أي محفظة ولن يُسجل دخل في التطبيق؛ يُسجل العائد كمستلم فقط. أصل الشهادة لا يتغير.'),
              style: TextStyle(fontSize: 12.5, color: p.textMuted, height: 1.5),
            ),
          ),
          FormSection(child: Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: phase == ButtonPhase.idle ? () => setState(() => _confirming = false) : null, icon: const Icon(LucideIcons.pencil, size: 16), label: Text(context.t('رجوع للتعديل'))))),
        ] else ...[
          FormSection(
            child: ChoiceGroup(label: context.t('طريقة الاستلام'), children: [
              ChoicePill(label: context.t('إلى محفظة'), selected: toWallet, onTap: () => setState(() => _method = 'wallet')),
              ChoicePill(label: context.t('بدون محفظة'), selected: !toWallet, onTap: () => setState(() => _method = 'no_wallet')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.t(toWallet ? 'سيتم تسجيل العائد كمستلم وإضافة قيمته إلى المحفظة التي تختارها.' : 'سيتم تسجيل العائد كمستلم دون إضافة أي مبلغ إلى المحافظ المسجلة في التطبيق.'),
              style: TextStyle(fontSize: 12, color: p.textMuted, height: 1.5),
            ),
          ),
          FormSection(child: MoneyField(label: context.t('المبلغ الفعلي'), controller: _amount, error: err('actualAmount'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ الاستلام'), value: _on, error: err('receivedDate'), onChanged: (d) => setState(() => _on = d))),
          if (toWallet) FormSection(child: WalletChoice(label: context.t('المحفظة المستلم فيها'), wallets: _wallets, value: _walletId, error: err('walletId'), onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, onChanged: (_) => touch())),
        ],
      ],
    );
  }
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
