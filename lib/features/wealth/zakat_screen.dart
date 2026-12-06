import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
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

/// «الزكاة» (web ZakatPage): the zakat base of investment gold and bank
/// certificates against the nisab (85 g of 21K at the recorded price) and the
/// hawl, the estimated amount at 2.5%, what you confirm, saved calculations and
/// payments. An estimate from your records — never a fatwa.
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
      PageHeading(context.t('الأموال الخاضعة للزكاة')),
      part(context.t('الذهب والفضة للادخار'), z.gold),
      const SizedBox(height: 10),
      part(context.t('الشهادات وعوائدها'), z.certificates),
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
                IconButton(visualDensity: VisualDensity.compact, tooltip: context.t('حذف'), icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted), onPressed: () => runAction(context, () => repos.wealth.deleteZakatPayment(pay.id), 'تم الحذف')),
              ]),
            ),
          FigureRow(label: context.t('الإجمالي'), strong: true, value: SignedMoney(o.paid)),
        ]),
      FootNote(context.t('هذه الأرقام حسابات تقديرية مبنية على بياناتك المسجلة والإعدادات التي تختارها، وليست فتوى. البرنامج لا يغني عن الرجوع إلى جهة إفتاء معتمدة، خاصة في الشهادات وعوائدها والديون والحاجات الأصلية.')),
    ]);
  }
}

class ZakatPaymentFormScreen extends StatefulWidget {
  const ZakatPaymentFormScreen({super.key});

  @override
  State<ZakatPaymentFormScreen> createState() => _ZakatPaymentFormScreenState();
}

class _ZakatPaymentFormScreenState extends State<ZakatPaymentFormScreen> with FormStateKit {
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  DateTime _on = today();

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل دفعة زكاة'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً'})) return;
          submit(() => Repos.of(context).wealth.addZakatPayment({'date': isoDay(_on), 'amount': _amount.text.trim(), 'notes': _notes.text.trim()}), 'تم تسجيل الدفعة');
        },
        children: [
          MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch()),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 1000, onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('للمتابعة فقط: لا تُغير الدفعة أي محفظة ولا تُسجل مصروفاً — سجّل المصروف بنفسك إن أردت.'))),
        ],
      );
}
