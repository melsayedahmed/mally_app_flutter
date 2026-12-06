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
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import 'asset_extras.dart';
import 'kit.dart';

IconData assetIcon(String category) => switch (category) {
      'real_estate' => LucideIcons.building2,
      'vehicle' => LucideIcons.car,
      'business' => LucideIcons.briefcase,
      'time_share' => LucideIcons.palmtree,
      _ => LucideIcons.gem,
    };

/// «الأصول والممتلكات» (web AssetsPage): your share of each asset's estimated
/// value (in net worth), what is left of prices bought in installments
/// (a liability), and every asset — owned first.
class AssetsScreen extends StatelessWidget {
  const AssetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الأصول والممتلكات'),
      actions: [IconButton(tooltip: context.t('أصل جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const AssetFormScreen()))],
      body: ServerView<AssetsOverview>(load: repos.wealth.assets, builder: (context, o, _) => _AssetsBody(o: o)),
    );
  }
}

class _AssetsBody extends StatelessWidget {
  const _AssetsBody({required this.o});

  final AssetsOverview o;

  @override
  Widget build(BuildContext context) {
    if (o.assets.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        EmptyCard(
          icon: LucideIcons.building2,
          title: context.t('لا توجد أصول بعد'),
          text: context.t('سجّل شقة أو أرضاً أو سيارة أو حصة في مشروع أو تايم شير بقيمته التقديرية، فتُضاف حصتك منه إلى صافي الثروة.'),
          action: PrimaryButton(label: context.t('أصل جديد'), icon: LucideIcons.plus, onPressed: () => openForm(context, const AssetFormScreen())),
        ),
      ]);
    }
    final history = [for (final h in o.history) if (h.value != null) h];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      StatGrid(children: [
        StatTile(label: context.t('حصتك من قيمة الأصول'), hint: context.t('أصول مملوكة ضمن صافي الثروة: {0}', [o.count]), child: SignedMoney(o.attributableValue)),
        StatTile(label: context.t('القيمة السوقية الكاملة'), child: SignedMoney(o.totalMarketValue)),
        StatTile(label: context.t('أقساط الأصول المتبقية'), hint: context.t('تُطرح من صافي الثروة كالتزام'), child: SignedMoney(o.installmentsRemaining)),
        if (o.excludedCount > 0) StatTile(label: context.t('خارج صافي الثروة'), child: Text('${o.excludedCount}')),
      ]),
      if (history.length >= 2) ...[
        PageHeading(context.t('قيمة الأصول في نهاية كل سنة')),
        GlassSurfaceBox(child: LineChart(points: [for (final h in history) (x: DateTime(h.year, 12, 31), y: h.value!)], format: (v) => moneyLabel(context, v), dateLabel: (d) => '${d.year}')),
      ],
      PageHeading(context.t('أصولك')),
      for (final a in o.assets) ...[_AssetCard(a: a), const SizedBox(height: 10)],
      FootNote(context.t('حصتك = آخر قيمة تقديرية × نسبة ملكيتك. لا تُعد زيادة التقدير دخلاً، وشراء الأصل ليس مصروفاً: الأصل يظهر بقيمته وما تبقى من ثمنه التزام.')),
    ]);
  }
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.a});

  final AssetItem a;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plan = a.plan;
    return GlassSurface(
      child: InkWell(
        onTap: () => pushPage(context, AssetScreen(id: a.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile(icon: assetIcon(a.category), background: p.brandSoft, foreground: p.brandText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text('${context.t(assetSubtypeLabels[a.subtype] ?? a.subtype)} · ${context.t(assetStatusLabels[a.status] ?? a.status)}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
              SignedMoney(a.attributableValue, style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (a.unrealizedGain != null) ToneBadge(label: '${context.t('ربح/خسارة غير محققة')}: ${moneyLabel(context, a.unrealizedGain!, signed: true)}', tone: a.unrealizedGain!.isNegative ? Tone.bad : Tone.good),
              if (a.realizedGain != null) ToneBadge(label: '${context.t('ربح محقق')}: ${moneyLabel(context, a.realizedGain!, signed: true)}', tone: a.realizedGain!.isNegative ? Tone.bad : Tone.good),
              if (a.status == 'owned' && !a.includeInNetWorth) ToneBadge(label: context.t('خارج صافي الثروة'), tone: Tone.warn),
              if (a.duplicateOf != null) ToneBadge(label: context.t('قد يكون مكرراً'), tone: Tone.warn),
              if (plan != null && plan.overdueCount > 0) ToneBadge(label: context.t('دفعات متأخرة: {0}', [plan.overdueCount]), tone: Tone.bad),
            ]),
            if (plan != null) ...[
              const SizedBox(height: 10),
              UsageBar(fraction: plan.paid.shareOf(plan.total).clamp(0, 1), color: p.income, semanticLabel: context.t('تم سداد {0}', [percentText(plan.progressPercent)])),
              const SizedBox(height: 4),
              Text(context.t('تم سداد {0} — المتبقي {1}', [percentText(plan.progressPercent), moneyLabel(context, plan.remaining)]), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// One asset (web AssetDetailPage): its value and your share, the gain, its
/// valuation history, its payment plan (installments, maintenance, fees) and
/// the payments made, and for a Time Share its maintenance by year.
class AssetScreen extends StatefulWidget {
  const AssetScreen({super.key, required this.id});

  final int id;

  @override
  State<AssetScreen> createState() => _AssetScreenState();
}

class _AssetScreenState extends State<AssetScreen> {
  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الأصل'),
      body: ServerView<(AssetDetail, AssetPlanView)>(
        load: () async => (await repos.wealth.asset(widget.id), await repos.wealth.assetPlan(widget.id)),
        builder: (context, d, _) => _AssetBody(d: d.$1, plan: d.$2),
      ),
    );
  }
}

class _AssetBody extends StatelessWidget {
  const _AssetBody({required this.d, required this.plan});

  final AssetDetail d;
  final AssetPlanView plan;

  Future<void> _menu(BuildContext context, String action) async {
    final a = d.asset;
    final repos = Repos.of(context);
    switch (action) {
      case 'revalue':
        await openForm(context, RevalueFormScreen(asset: a));
      case 'edit':
        await openForm(context, AssetFormScreen(asset: a));
      case 'sell':
        await openForm(context, SellAssetFormScreen(asset: a));
      case 'unsell':
        if (await confirmAction(context, title: context.t('إلغاء البيع'), message: context.t('يعود الأصل مملوكاً ويُحسب في صافي الثروة.'), confirmLabel: context.t('إلغاء البيع'), destructive: false) && context.mounted) {
          await runAction(context, () => repos.wealth.unsellAsset(a.id), 'تم إلغاء البيع');
        }
      case 'archive':
        await runAction(context, () => repos.wealth.setAssetStatus(a.id, a.status == 'archived' ? 'owned' : 'archived'), a.status == 'archived' ? 'تمت الاستعادة' : 'تمت الأرشفة');
      case 'series':
        await openForm(context, AssetSeriesFormScreen(assetId: a.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = d.asset;
    final open = [for (final l in plan.lines) if (l.status != 'paid') l];
    final valuations = [...d.valuations]..sort((x, y) => x.valuedOn.compareTo(y.valuedOn));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconTile(icon: assetIcon(a.category), background: p.brandSoft, foreground: p.brandText),
            const SizedBox(width: 12),
            Expanded(child: Text(a.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong))),
            PopupMenuButton<String>(
              tooltip: context.t('إجراءات'),
              onSelected: (v) => _menu(context, v),
              itemBuilder: (_) => [
                if (a.status == 'owned') PopupMenuItem(value: 'revalue', child: Text(context.t('تحديث القيمة'))),
                PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                if (a.status == 'owned') PopupMenuItem(value: 'series', child: Text(context.t('إضافة أقساط أو صيانة'))),
                if (a.status == 'owned') PopupMenuItem(value: 'sell', child: Text(context.t('تسجيل البيع'))),
                if (a.status == 'sold') PopupMenuItem(value: 'unsell', child: Text(context.t('إلغاء البيع'))),
                if (a.status != 'sold') PopupMenuItem(value: 'archive', child: Text(context.t(a.status == 'archived' ? 'استعادة' : 'أرشفة'))),
              ],
            ),
          ]),
          const SizedBox(height: 12),
          Text(context.t('حصتك من القيمة'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
          SignedMoney(a.attributableValue, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: p.textStrong)),
          Text(context.t('{0}% ملكية · آخر تقييم {1}', [a.ownershipPercent, a.valuedOn == null ? '—' : context.longDate(a.valuedOn!)]), style: TextStyle(fontSize: 12, color: p.textFaint)),
        ]),
      ),
      const SizedBox(height: 12),
      FigureCard(children: [
        FigureRow(label: context.t('القيمة السوقية الكاملة'), value: SignedMoney(a.totalMarketValue)),
        FigureRow(label: context.t('تكلفة الشراء (حصتك)'), value: a.attributableCost == null ? Text(context.t('غير مسجلة')) : SignedMoney(a.attributableCost!)),
        if (a.unrealizedGain != null) FigureRow(label: context.t('ربح/خسارة غير محققة'), value: Row(mainAxisSize: MainAxisSize.min, children: [SignedMoney(a.unrealizedGain!, signed: true), const SizedBox(width: 6), PercentText(a.unrealizedGainPercent)])),
        if (a.status == 'sold') FigureRow(label: context.t('سعر البيع'), hint: a.soldOn == null ? null : context.longDate(a.soldOn!), value: a.salePrice == null ? const Text('—') : SignedMoney(a.salePrice!)),
        if (a.realizedGain != null) FigureRow(label: context.t('ربح/خسارة محققة'), value: SignedMoney(a.realizedGain!, signed: true)),
        FigureRow(label: context.t('ضمن صافي الثروة'), value: Text(context.t(a.counts ? 'نعم' : 'لا'))),
        if (d.rental != null) FigureRow(label: context.t('الإيجار المحصل (آخر 12 شهراً)'), hint: d.rental!.source, value: SignedMoney(d.rental!.last12Months)),
      ]),
      if (valuations.length >= 2) ...[
        PageHeading(context.t('تاريخ تغير القيمة')),
        GlassSurfaceBox(child: LineChart(points: [for (final v in valuations) (x: v.valuedOn, y: v.newValue)], format: (v) => moneyLabel(context, v), dateLabel: context.longDate)),
      ],
      if (valuations.isNotEmpty) ...[
        PageHeading(context.t('التقييمات')),
        FigureCard(children: [
          for (final v in valuations.reversed) FigureRow(label: context.longDate(v.valuedOn), hint: v.note, value: SignedMoney(v.newValue)),
        ]),
      ],
      PageHeading(
        context.t('خطة الدفع'),
        action: a.status == 'owned' && open.isNotEmpty ? TextButton.icon(onPressed: () => openForm(context, AssetPayFormScreen(assetId: a.id, lines: open)), icon: const Icon(LucideIcons.banknote, size: 16), label: Text(context.t('دفع'))) : null,
      ),
      if (plan.lines.isEmpty)
        EmptyCard(
          icon: LucideIcons.calendarClock,
          title: context.t('لا توجد خطة دفع'),
          text: context.t('أضف الأقساط أو الصيانة السنوية فتظهر مواعيدها ومتبقيها، وتُحسب الأقساط المتبقية التزاماً.'),
          action: a.status == 'owned' ? OutlinedButton(onPressed: () => openForm(context, AssetSeriesFormScreen(assetId: a.id)), child: Text(context.t('إضافة أقساط أو صيانة'))) : null,
        )
      else ...[
        StatGrid(children: [
          StatTile(label: context.t('الإجمالي'), child: SignedMoney(plan.total)),
          StatTile(label: context.t('المدفوع'), hint: percentText(plan.progressPercent), child: SignedMoney(plan.paid)),
          StatTile(label: context.t('المتبقي'), child: SignedMoney(plan.remaining)),
          if (plan.overdueCount > 0) StatTile(label: context.t('متأخر'), hint: context.t('{0} دفعة', [plan.overdueCount]), child: SignedMoney(plan.overdueAmount, style: TextStyle(color: p.expense))),
        ]),
        const SizedBox(height: 10),
        FigureCard(children: [
          for (final l in open.take(12))
            FigureRow(
              label: l.label,
              hint: '${l.date == null ? context.t('بانتظار موعد الاستلام') : context.longDate(l.date!)} · ${context.t(assetLineStatusLabels[l.status] ?? l.status)}',
              value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [SignedMoney(l.remaining, style: TextStyle(color: l.status == 'overdue' ? p.expense : null)), if (!l.paid.isZero) Text(context.t('مدفوع {0}', [moneyLabel(context, l.paid)]), style: TextStyle(fontSize: 11, color: p.textFaint))]),
            ),
          if (open.length > 12) FigureRow(label: context.t('و{0} دفعة أخرى', [open.length - 12]), value: const SizedBox()),
        ]),
      ],
      if (a.category == 'time_share' || plan.timeShareYears.isNotEmpty) TimeShareYearsSection(asset: a, years: plan.timeShareYears),
      if (plan.payments.isNotEmpty) ...[
        PageHeading(context.t('المدفوعات')),
        FigureCard(children: [
          for (final pay in plan.payments)
            InkWell(
              onLongPress: pay.reversedAt != null ? null : () => _reverse(context, pay),
              child: FigureRow(
                label: context.longDate(pay.date),
                hint: [
                  pay.method == 'wallet' ? (pay.walletName ?? context.t('محفظة')) : context.t('من خارج المحافظ'),
                  if (!pay.costAmount.isZero) context.t('منها صيانة ورسوم {0}', [moneyLabel(context, pay.costAmount)]),
                  if (pay.reversedAt != null) context.t('ملغاة: {0}', [pay.reversalReason ?? '']),
                ].join(' · '),
                value: Row(mainAxisSize: MainAxisSize.min, children: [
                  SignedMoney(pay.amount, style: TextStyle(decoration: pay.reversedAt != null ? TextDecoration.lineThrough : null)),
                  if (pay.reversedAt == null)
                    IconButton(visualDensity: VisualDensity.compact, tooltip: context.t('إلغاء الدفعة'), icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted), onPressed: () => _reverse(context, pay)),
                ]),
              ),
            ),
        ]),
      ],
      AssetDetailsCard(asset: a),
      AssetDocumentsSection(assetId: a.id, documents: plan.documents),
      AssetNotesSection(assetId: a.id, notes: plan.notes),
      FootNote(context.t('الجزء من الدفعة الخاص بالثمن ينقص الالتزام ولا يُعد مصروفاً، والصيانة والرسوم تُسجل مصروفاً في «صيانة ورسوم الأصول» عند الدفع من محفظة.')),
    ]);
  }

  Future<void> _reverse(BuildContext context, AssetPayment pay) async {
    final reason = await askReason(context, title: context.t('إلغاء الدفعة'), message: context.t('تبقى الدفعة في السجل ملغاة، ويعود مبلغها للمحفظة إن كانت منها.'), confirmLabel: context.t('إلغاء الدفعة'));
    if (reason == null || !context.mounted) return;
    await runAction(context, () => Repos.of(context).wealth.reverseAssetPayment(d.asset.id, pay.id, reason), 'تم إلغاء الدفعة');
  }
}

// ---------------------------------------------------------------- forms

/// A new asset, or its edit (the value changes through a revaluation, so its history stays complete).
class AssetFormScreen extends StatefulWidget {
  const AssetFormScreen({super.key, this.asset});

  final AssetItem? asset;

  @override
  State<AssetFormScreen> createState() => _AssetFormScreenState();
}

class _AssetFormScreenState extends State<AssetFormScreen> with FormStateKit {
  late final AssetItem? _a = widget.asset;
  late String _category = _a?.category ?? 'real_estate';
  late String _subtype = _a?.subtype ?? 'apartment';
  late final _name = TextEditingController(text: _a?.name ?? '');
  late final _price = TextEditingController(text: _a?.purchasePrice == null ? '' : plainAmount(_a!.purchasePrice!));
  late final _value = TextEditingController();
  late final _ownership = TextEditingController(text: _a?.ownershipPercent ?? '100');
  late final _notes = TextEditingController(text: _a?.notes ?? '');
  late DateTime? _purchaseDate = _a?.purchaseDate;
  late bool _include = _a?.includeInNetWorth ?? true;

  @override
  void dispose() {
    for (final c in [_name, _price, _value, _ownership, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final found = <String, String>{
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      if (_a == null && !amountOk(_value.text, allowZero: true)) 'currentValue': 'أدخل مبلغاً صحيحاً',
      if (_price.text.trim().isNotEmpty && !amountOk(_price.text, allowZero: true)) 'purchasePrice': 'أدخل مبلغاً صحيحاً',
    };
    if (invalid(found)) return;
    final body = {
      'category': _category,
      'subtype': _subtype,
      'name': _name.text.trim(),
      'purchaseDate': _purchaseDate == null ? null : isoDay(_purchaseDate!),
      'purchasePrice': _price.text.trim().isEmpty ? null : _price.text.trim(),
      'ownershipPercent': _ownership.text.trim(),
      'includeInNetWorth': _include,
      'notes': _notes.text.trim(),
      'details': _a?.details ?? const {},
      // Kept as it is: an edit here never unlinks the rent's income source.
      if (_a != null) 'incomeSourceId': _a.incomeSourceId,
      if (_a != null) 'valueBasis': _a.valueBasis,
      if (_a == null) 'currentValue': _value.text.trim(),
    };
    final repos = Repos.of(context);
    submit(() async => _a == null ? await repos.wealth.createAsset(body) : await repos.wealth.updateAsset(_a.id, body), _a == null ? 'تمت إضافة الأصل' : 'تم حفظ الأصل');
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: context.t(_a == null ? 'أصل جديد' : 'تعديل الأصل'),
      saveLabel: context.t(_a == null ? 'إضافة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: _save,
      children: [
        ChoiceGroup(label: context.t('الفئة'), children: [
          for (final c in assetCategories)
            ChoicePill(
              label: context.t(assetCategoryLabels[c]!),
              icon: assetIcon(c),
              selected: _category == c,
              onTap: () => setState(() {
                _category = c;
                _subtype = assetSubtypes[c]!.first;
                dirty = true;
              }),
            ),
        ]),
        FormSection(
          child: ChoiceGroup(label: context.t('النوع'), error: err('subtype'), children: [
            for (final s in assetSubtypes[_category]!) ChoicePill(label: context.t(assetSubtypeLabels[s]!), selected: _subtype == s, onTap: () => setState(() => _subtype = s)),
          ]),
        ),
        FormSection(child: MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 120, hint: context.t('مثال: شقة التجمع'), error: err('name'), onChanged: (_) => touch())),
        if (_a == null) FormSection(child: MoneyField(label: context.t('القيمة التقديرية الحالية'), controller: _value, error: err('currentValue'), onChanged: (_) => touch())),
        FormSection(child: MoneyField(label: context.t('سعر الشراء (اختياري)'), controller: _price, error: err('purchasePrice'), onChanged: (_) => touch())),
        FormSection(child: OptionalDateChoice(label: context.t('تاريخ الشراء (اختياري)'), value: _purchaseDate, onChanged: (d) => setState(() => _purchaseDate = d))),
        FormSection(child: MallyTextField(label: context.t('نسبة ملكيتك %'), controller: _ownership, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('ownershipPercent'), onChanged: (_) => touch())),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(icon: LucideIcons.scale, title: context.t('احسبه ضمن صافي الثروة'), subtitle: context.t('ألغِه لأصل مسجل في مكان آخر حتى لا يُحسب مرتين.'), value: _include, onChanged: (v) => setState(() => _include = v)),
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 2000, onChanged: (_) => touch())),
        FormSection(child: Notice(text: context.t('الذهب والفضة والأسهم المقيدة في البورصة والمحافظ لها صفحاتها وقيمها في صافي الثروة؛ لا تسجلها هنا حتى لا تُحتسب مرتين.'), tone: Tone.warn)),
      ],
    );
  }
}

class RevalueFormScreen extends StatefulWidget {
  const RevalueFormScreen({super.key, required this.asset});

  final AssetItem asset;

  @override
  State<RevalueFormScreen> createState() => _RevalueFormScreenState();
}

class _RevalueFormScreenState extends State<RevalueFormScreen> with FormStateKit {
  final _value = TextEditingController();
  final _note = TextEditingController();
  DateTime _on = today();

  @override
  void dispose() {
    _value.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تحديث القيمة'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_value.text, allowZero: true)) 'value': 'أدخل مبلغاً صحيحاً'})) return;
          submit(() => Repos.of(context).wealth.revalueAsset(widget.asset.id, value: _value.text.trim(), on: _on, note: _note.text), 'تم تحديث القيمة');
        },
        children: [
          Text(context.t('القيمة الحالية {0}', [moneyLabel(context, widget.asset.currentValue)]), style: TextStyle(color: context.palette.textMuted)),
          FormSection(child: MoneyField(label: context.t('القيمة التقديرية الجديدة'), controller: _value, error: err('value'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ التقييم'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: MallyTextField(label: context.t('ملاحظة (اختياري)'), controller: _note, maxLength: 500, hint: context.t('مثال: تقييم السمسار'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('التقييم لا يُعد دخلاً ولا مصروفاً: يغير قيمة الأصل في صافي الثروة فقط، ويُحفظ في سجل التقييمات.'))),
        ],
      );
}

class SellAssetFormScreen extends StatefulWidget {
  const SellAssetFormScreen({super.key, required this.asset});

  final AssetItem asset;

  @override
  State<SellAssetFormScreen> createState() => _SellAssetFormScreenState();
}

class _SellAssetFormScreenState extends State<SellAssetFormScreen> with FormStateKit {
  final _price = TextEditingController();
  DateTime _on = today();

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل البيع'),
        saveLabel: context.t('تسجيل البيع'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_price.text.trim().isNotEmpty && !amountOk(_price.text, allowZero: true)) 'salePrice': 'أدخل مبلغاً صحيحاً'})) return;
          submit(() => Repos.of(context).wealth.sellAsset(widget.asset.id, on: _on, price: _price.text.trim().isEmpty ? null : _price.text.trim()), 'تم تسجيل البيع');
        },
        children: [
          MoneyField(label: context.t('سعر البيع (اختياري)'), controller: _price, error: err('salePrice'), onChanged: (_) => touch()),
          FormSection(child: PickDate(label: context.t('تاريخ البيع'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: Notice(text: context.t('يخرج الأصل من ممتلكاتك الحالية ومن صافي الثروة ويبقى سجله. لا تُنشأ أي عملية في محافظك؛ سعر البيع يُحفظ لحساب الربح أو الخسارة المحققة فقط.'), tone: Tone.warn)),
        ],
      );
}

/// A payment toward the plan: to one line, or the earliest unpaid lines first.
class AssetPayFormScreen extends StatefulWidget {
  const AssetPayFormScreen({super.key, required this.assetId, required this.lines});

  final int assetId;
  final List<AssetPlanLine> lines;

  @override
  State<AssetPayFormScreen> createState() => _AssetPayFormScreenState();
}

class _AssetPayFormScreenState extends State<AssetPayFormScreen> with FormStateKit {
  late final _amount = TextEditingController(text: widget.lines.isEmpty ? '' : plainAmount(widget.lines.first.remaining));
  final _notes = TextEditingController();
  DateTime _on = today();
  String _method = 'wallet';
  int? _walletId;
  int? _lineId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    _lineId = widget.lines.firstOrNull?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('دفع'),
        saveLabel: context.t('تسجيل الدفعة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final found = {
            if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً',
            if (_method == 'wallet' && _walletId == null) 'walletId': 'اختر المحفظة',
          };
          if (invalid(found)) return;
          submit(
            () => Repos.of(context).wealth.payAsset(widget.assetId, {'date': isoDay(_on), 'amount': _amount.text.trim(), 'method': _method, 'walletId': _method == 'wallet' ? _walletId : null, 'lineId': _lineId, 'notes': _notes.text.trim()}),
            'تم تسجيل الدفعة',
          );
        },
        children: [
          ChoiceGroup(label: context.t('الدفعة'), children: [
            ChoicePill(label: context.t('الأقدم أولاً'), selected: _lineId == null, onTap: () => setState(() => _lineId = null)),
            for (final l in widget.lines.take(8))
              ChoicePill(
                label: '${l.label} · ${l.date == null ? '—' : context.shortDate(l.date!)}',
                selected: _lineId == l.id,
                onTap: () => setState(() {
                  _lineId = l.id;
                  _amount.text = plainAmount(l.remaining);
                }),
              ),
          ]),
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(
            child: ChoiceGroup(label: context.t('طريقة الدفع'), children: [
              ChoicePill(label: context.t('من محفظة'), selected: _method == 'wallet', onTap: () => setState(() => _method = 'wallet')),
              ChoicePill(label: context.t('من خارج المحافظ'), selected: _method == 'external', onTap: () => setState(() => _method = 'external')),
            ]),
          ),
          if (_method == 'wallet') FormSection(child: WalletChoice(label: context.t('المحفظة'), wallets: _wallets, value: _walletId, error: err('walletId'), onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, onChanged: (_) => touch())),
        ],
      );
}

/// Repeating installments or maintenance written as dated lines (count × every N months).
class AssetSeriesFormScreen extends StatefulWidget {
  const AssetSeriesFormScreen({super.key, required this.assetId});

  final int assetId;

  @override
  State<AssetSeriesFormScreen> createState() => _AssetSeriesFormScreenState();
}

class _AssetSeriesFormScreenState extends State<AssetSeriesFormScreen> with FormStateKit {
  final _amount = TextEditingController();
  final _count = TextEditingController(text: '12');
  String _kind = 'installment';
  int _interval = 1;
  DateTime _start = today();

  @override
  void dispose() {
    _amount.dispose();
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('إضافة أقساط أو صيانة'),
        saveLabel: context.t('إضافة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final n = int.tryParse(_count.text.trim());
          if (invalid({if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً', if (n == null || n < 1 || n > 600) 'count': 'من 1 إلى 600 دفعة'})) return;
          submit(() => Repos.of(context).wealth.addAssetSeries(widget.assetId, {'kind': _kind, 'amount': _amount.text.trim(), 'intervalMonths': _interval, 'count': n, 'startDate': isoDay(_start)}), 'تمت الإضافة');
        },
        children: [
          ChoiceGroup(label: context.t('النوع'), children: [
            ChoicePill(label: context.t('قسط'), selected: _kind == 'installment', onTap: () => setState(() => _kind = 'installment')),
            ChoicePill(label: context.t('صيانة'), selected: _kind == 'maintenance', onTap: () => setState(() => _kind = 'maintenance')),
          ]),
          FormSection(child: MoneyField(label: context.t('مبلغ كل دفعة'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('كل'), children: [
              for (final (m, l) in const [(1, 'شهري'), (3, 'كل 3 شهور'), (6, 'كل 6 شهور'), (12, 'سنوي')]) ChoicePill(label: context.t(l), selected: _interval == m, onTap: () => setState(() => _interval = m)),
            ]),
          ),
          FormSection(child: MallyTextField(label: context.t('عدد الدفعات'), controller: _count, ltr: true, keyboardType: TextInputType.number, error: err('count'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ أول دفعة'), value: _start, onChanged: (d) => setState(() => _start = d))),
        ],
      );
}
