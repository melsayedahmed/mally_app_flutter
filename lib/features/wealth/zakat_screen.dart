import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/wealth/wealth_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/common.dart';
import 'kit.dart';

const _dueLabels = {'yes': 'مستحقة', 'no': 'غير مستحقة', 'unknown': 'غير معروف'};
const _nisabLabels = {'met': 'بلغ النصاب', 'not_met': 'أقل من النصاب', 'unknown': 'غير معروف', 'not_applicable': 'لا ينطبق'};
const _hawlLabels = {'completed': 'اكتمل الحول', 'not_completed': 'لم يكتمل الحول', 'unknown': 'بداية الحول غير محددة', 'not_applicable': 'لا ينطبق'};
const _statusLabels = {'estimate': 'تقدير حسابي', 'conditions_met': 'الشروط مكتملة حسب الإعدادات المختارة', 'needs_review': 'يحتاج مراجعة', 'not_due': 'غير مستحق حسب الإعدادات المختارة'};

/// «الزكاة» (web ZakatPage): the zakat base of investment gold, bank
/// certificates and whatever else you tick (each wallet, stocks and funds,
/// silver, money lent, assets by category; debts to deduct) against the nisab
/// (85 g of 21K at the recorded price) and the hawl, the estimated amount at
/// 2.5%, what you confirm, saved calculations and payments. An estimate from
/// your records — never a fatwa.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final Map<String, bool> _confirm = {for (final k in zakatConfirmationKeys) k: false};

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الزكاة'),
      body: ServerView<(ZakatPreview, ZakatOverview)>(
        reloadKey: _confirm.entries.where((e) => e.value).map((e) => e.key).join(','),
        load: () async => (await repos.wealth.zakatPreview(_confirm), await repos.wealth.zakat()),
        builder: (context, d, _) => _body(context, d.$1, d.$2),
      ),
    );
  }

  Widget _body(BuildContext context, ZakatPreview z, ZakatOverview o) {
    final p = context.palette;
    final repos = Repos.of(context);
    Widget part(String title, ZakatPart x) => FigureCard(title: title, children: [
          FigureRow(label: context.t('الوعاء'), value: SignedMoney(x.base)),
          FigureRow(label: context.t('الزكاة بنسبة 2.5%'), value: SignedMoney(x.amount)),
          FigureRow(label: context.t('النصاب'), value: Text(context.t(_nisabLabels[x.nisab] ?? x.nisab))),
          FigureRow(label: context.t('الحول'), value: Text(context.t(_hawlLabels[x.hawl] ?? x.hawl))),
          FigureRow(label: context.t('الحالة'), value: Text(context.t(_dueLabels[x.due] ?? x.due))),
        ]);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('الزكاة التقديرية المستحقة'), style: TextStyle(fontSize: 13, color: p.textMuted)),
          SignedMoney(z.estimatedZakat, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: p.textStrong)),
          const SizedBox(height: 4),
          Text(context.t('الحساب على الوعاء كله: {0}', [moneyLabel(context, z.calculatedAmount)]), style: TextStyle(fontSize: 12, color: p.textFaint)),
          Text('${context.longDate(z.date)} · ${z.hijriDate}', style: TextStyle(fontSize: 12, color: p.textFaint)),
        ]),
      ),
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(label: context.t('الوعاء الكلي'), child: SignedMoney(z.combinedBase)),
        StatTile(label: context.t('قيمة النصاب'), hint: context.t('{0} جم عيار {1}', [z.nisabGrams, z.nisabKarat]), child: z.nisabValue == null ? Text(context.t('بدون سعر')) : SignedMoney(z.nisabValue!)),
      ]),
      PageHeading(context.t('الحول')),
      FigureCard(children: [
        FigureRow(label: context.t('بداية الحول'), value: Text(z.hawlStart == null ? context.t('غير محددة') : context.longDate(z.hawlStart!))),
        if (z.hawlCompletesOn != null) FigureRow(label: context.t('يكتمل في'), value: Text(context.longDate(z.hawlCompletesOn!))),
        FigureRow(label: context.t('الحالة'), value: Text(context.t(_hawlLabels[z.hawlState] ?? z.hawlState))),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: OptionalDateChoice(label: context.t('تاريخ بداية الحول'), value: o.hawlStartDate, onChanged: (d) => runAction(context, () => repos.wealth.setHawlStart(d), 'تم الحفظ')),
        ),
      ]),
      PageHeading(context.t('اختار اللي يدخل في الزكاة')),
      ZakatChoicesCard(preview: z, overview: o),
      PageHeading(context.t('الأموال الخاضعة للزكاة')),
      part(context.t('الذهب للادخار'), z.gold),
      const SizedBox(height: 10),
      part(context.t('الشهادات وعوائدها'), z.certificates),
      if (z.others != null && z.others!.part.included) ...[
        const SizedBox(height: 10),
        part(context.t('الأموال الأخرى المختارة'), z.others!.part),
      ],
      PageHeading(context.t('ما تؤكده')),
      GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(children: [
          for (final k in zakatConfirmationKeys) ToggleRow(title: context.t(zakatConfirmationLabels[k]!), value: _confirm[k]!, onChanged: (v) => setState(() => _confirm[k] = v)),
        ]),
      ),
      if (z.warnings.isNotEmpty) ...[const SizedBox(height: 12), Notice(text: [for (final w in z.warnings) '• ${context.t(w)}'].join('\n'), tone: Tone.warn, icon: LucideIcons.triangleAlert)],
      const SizedBox(height: 12),
      PrimaryButton(
        label: context.t('حفظ هذا الحساب'),
        icon: LucideIcons.save,
        onPressed: () async {
          final label = await askReason(context, title: context.t('حفظ الحساب'), message: context.t('اسم للحساب (مثال: زكاة 1448)'), confirmLabel: context.t('حفظ'));
          if (label == null || !context.mounted) return;
          await runAction(context, () => repos.wealth.saveZakat(_confirm, label), 'تم حفظ الحساب');
        },
      ),
      PageHeading(context.t('الحسابات المحفوظة')),
      if (o.calculations.isEmpty)
        Text(context.t('لا توجد حسابات محفوظة'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (final c in o.calculations)
            FigureRow(
              label: c.label ?? context.longDate(c.date),
              hint: '${context.longDate(c.date)} · ${context.t(_statusLabels[c.status] ?? c.status)}',
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                SignedMoney(c.estimatedZakat),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.t('حذف'),
                  icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                  onPressed: () async {
                    if (await confirmAction(context, title: context.t('حذف الحساب'), message: context.t('يُحذف الحساب المحفوظ فقط؛ لا تتغير أي بيانات.'), confirmLabel: context.t('حذف')) && context.mounted) {
                      await runAction(context, () => repos.wealth.deleteZakat(c.id), 'تم الحذف');
                    }
                  },
                ),
              ]),
            ),
        ]),
      PageHeading(context.t('المدفوع من الزكاة'), action: TextButton.icon(onPressed: () => openForm(context, const ZakatPaymentFormScreen()), icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('تسجيل دفعة')))),
      if (o.payments.isEmpty)
        Text(context.t('لا توجد مدفوعات مسجلة'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (final pay in o.payments)
            FigureRow(
              label: context.longDate(pay.date),
              hint: pay.notes,
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                SignedMoney(pay.amount),
                PopupMenuButton<String>(
                  tooltip: context.t('خيارات'),
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  icon: Icon(LucideIcons.ellipsisVertical, size: 16, color: p.textMuted),
                  onSelected: (v) => v == 'edit' ? openForm(context, ZakatPaymentFormScreen(editing: pay)) : runAction(context, () => repos.wealth.deleteZakatPayment(pay.id), 'تم الحذف'),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                    PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
                  ],
                ),
              ]),
            ),
          FigureRow(label: context.t('الإجمالي'), strong: true, value: SignedMoney(o.paid)),
        ]),
      FootNote(context.t('هذه الأرقام حسابات تقديرية مبنية على بياناتك المسجلة والإعدادات التي تختارها، وليست فتوى. البرنامج لا يغني عن الرجوع إلى جهة إفتاء معتمدة، خاصة في الشهادات وعوائدها والديون والحاجات الأصلية.')),
    ]);
  }
}

class ZakatPaymentFormScreen extends StatefulWidget {
  const ZakatPaymentFormScreen({super.key, this.editing});

  /// A payment being edited (web «تعديل دفعة زكاة»); null: a new one.
  final ({int id, DateTime date, Money amount, String? notes})? editing;

  @override
  State<ZakatPaymentFormScreen> createState() => _ZakatPaymentFormScreenState();
}

class _ZakatPaymentFormScreenState extends State<ZakatPaymentFormScreen> with FormStateKit {
  late final _amount = TextEditingController(text: widget.editing?.amount.formatAbs().replaceAll(',', '') ?? '');
  late final _notes = TextEditingController(text: widget.editing?.notes ?? '');
  late DateTime _on = widget.editing?.date ?? today();

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(widget.editing == null ? 'تسجيل دفعة زكاة' : 'تعديل دفعة زكاة'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً'})) return;
          final body = {'date': isoDay(_on), 'amount': _amount.text.trim(), 'notes': _notes.text.trim()};
          final e = widget.editing;
          if (e != null) {
            submit(() => Repos.of(context).wealth.updateZakatPayment(e.id, body), 'تم تعديل الدفعة');
          } else {
            submit(() => Repos.of(context).wealth.addZakatPayment(body), 'تم تسجيل الدفعة');
          }
        },
        children: [
          MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch()),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 1000, onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('للمتابعة فقط: لا تُغير الدفعة أي محفظة ولا تُسجل مصروفاً — سجّل المصروف بنفسك إن أردت.'))),
        ],
      );
}

/// «اختار اللي يدخل في الزكاة»: a checkbox for the gold, the certificates, each
/// wallet, the stocks and funds, the silver, the money lent, the assets by
/// category, and each debt that can be deducted — each with today's value.
/// Ticking saves the choice in the zakat settings (the calculation reloads);
/// nothing else changes.
class ZakatChoicesCard extends StatelessWidget {
  const ZakatChoicesCard({super.key, required this.preview, required this.overview});

  final ZakatPreview preview;
  final ZakatOverview overview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    final extra = overview.extra;
    final others = preview.others;
    final items = others?.items ?? const <ZakatOtherItem>[];
    final wallets = [for (final i in items) if (i.part == 'wallets') i];
    final assets = [for (final i in items) if (!i.deduction && i.part != 'wallets') i];
    final deductions = [for (final i in items) if (i.deduction) i];
    int walletId(ZakatOtherItem i) => int.parse(i.key.split(':')[1]);

    Future<void> save(Map<String, Object?> patch) => runAction(context, () => repos.wealth.setZakatChoices(patch), 'تم الحفظ');
    Future<void> saveExtra(ZakatExtra next) => save({'extra': next.toJson()});
    Future<void> setPart(String part, bool on) => saveExtra(extra.copyWith(parts: on ? [...extra.parts.where((x) => x != part), part] : [for (final x in extra.parts) if (x != part) x]));
    Future<void> setWallet(int id, bool on) {
      if (on && !extra.parts.contains('wallets')) {
        // Ticking one wallet alone: that wallet only.
        return saveExtra(extra.copyWith(parts: [...extra.parts, 'wallets'], excludedWallets: [for (final w in wallets) if (walletId(w) != id) walletId(w)]));
      }
      return saveExtra(extra.copyWith(excludedWallets: on ? [for (final w in extra.excludedWallets) if (w != id) w] : [...extra.excludedWallets, id]));
    }

    Future<void> toggle(ZakatOtherItem i, bool on) {
      if (i.part != 'assets') return setPart(i.part, on);
      final category = i.key.split(':')[1];
      return saveExtra(extra.copyWith(assetCategories: on ? [...extra.assetCategories, category] : [for (final c in extra.assetCategories) if (c != category) c]));
    }

    Widget row(String label, Money? amount, bool value, ValueChanged<bool> onChanged, {String? hint, bool nested = false}) => InkWell(
          onTap: () => onChanged(!value),
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: nested ? 28 : 0, top: 2, bottom: 2),
            child: Row(children: [
              Checkbox(value: value, onChanged: (v) => onChanged(v ?? false), visualDensity: VisualDensity.compact),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 14, color: p.textStrong)),
                  if (hint != null) Text(hint, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                ]),
              ),
              if (amount != null) SignedMoney(amount),
            ]),
          ),
        );

    Widget heading(String text) => Padding(padding: const EdgeInsets.only(top: 8, bottom: 2), child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted)));

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('علّم على اللي عايزه يتحسب، والحساب بيتحدّث على طول. الاختيار بيتحفظ في إعداداتك، ومفيش أي حاجة تانية بتتغير.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
        heading(context.t('أموالك')),
        row(context.t('الذهب الاستثماري'), preview.goldValue, overview.includeGold, (v) => save({'includeGold': v})),
        row(context.t('الشهادات البنكية'), preview.certificatesHeld, overview.includeCertificates, (v) => save({'includeCertificates': v})),
        if (others == null || !others.available)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Notice(text: context.t('المحافظ والأسهم وباقي أموالك معروفة بقيمتها النهارده بس، فبتظهر هنا وتتحسب لما يكون تاريخ الحساب النهارده.')),
          )
        else ...[
          if (wallets.isNotEmpty) ...[
            row(
              context.t('الكاش والحسابات والمحافظ'),
              null,
              extra.parts.contains('wallets') && wallets.any((w) => w.included),
              (v) => saveExtra(extra.copyWith(parts: v ? [...extra.parts.where((x) => x != 'wallets'), 'wallets'] : [for (final x in extra.parts) if (x != 'wallets') x], excludedWallets: v ? const [] : extra.excludedWallets)),
              hint: context.t('كل المحافظ، أو علّم على اللي عايزه بس'),
            ),
            for (final w in wallets) row(w.label, w.amount, w.included, (v) => setWallet(walletId(w), v), nested: true),
          ],
          for (final i in assets)
            row(
              i.part == 'assets' ? context.t('{0} (أصول)', [context.t(i.label)]) : context.t(i.label),
              i.amount,
              i.included,
              (v) => toggle(i, v),
              hint: i.part == 'assets' ? context.t('الأصول اللي بتستخدمها (بيتك، عربيتك) غالبًا مالهاش زكاة؛ علّم على اللي للتجارة أو الاستثمار.') : null,
            ),
          if (items.isEmpty) Text(context.t('مفيش محافظ أو أموال تانية برصيد النهارده.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
          heading(context.t('ديون تتخصم من الأموال المختارة')),
          if (deductions.isEmpty)
            Text(context.t('مفيش ديون عليك مسجلة.'), style: TextStyle(fontSize: 12, color: p.textMuted))
          else
            for (final i in deductions) row(context.t(i.label), i.amount, i.included, (v) => toggle(i, v)),
          const SizedBox(height: 4),
          Text(context.t('خصم الديون رأي فقهي؛ اختاره لو ده اللي بتتبعه. بيتخصم من الأموال المختارة هنا بس، مش من الذهب والشهادات.'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
        ],
      ]),
    );
  }
}
