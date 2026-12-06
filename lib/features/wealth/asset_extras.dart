import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/files/file_actions.dart';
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
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import 'kit.dart';

// An asset's details by category (packages/shared ASSET_DETAIL_SCHEMAS), its
// documents, its timeline notes and a Time Share's years (web features/assets).

enum _Kind { text, longText, decimal, whole, date, money, choice }

class _Field {
  const _Field(this.key, this.label, this.kind, {this.choices, this.max = 120, this.group});
  final String key;
  final String label;
  final _Kind kind;
  final Map<String, String>? choices;
  final int max;
  final String? group;
}

const areaUnitLabels = {'sqm': 'متر مربع', 'qirat': 'قيراط', 'feddan': 'فدان'};
const finishingLabels = {'core_shell': 'بدون تشطيب', 'semi_finished': 'نصف تشطيب', 'fully_finished': 'تشطيب كامل', 'furnished': 'مفروش'};
const propertyStatusLabels = {'off_plan': 'على الماكيت', 'under_construction': 'تحت الإنشاء', 'ready': 'جاهز للاستلام', 'delivered': 'تم الاستلام', 'rented': 'مؤجَّر', 'resale': 'إعادة بيع'};
const _usageUnitLabels = {'days': 'أيام', 'weeks': 'أسابيع'};
const _months = {'1': 'يناير', '2': 'فبراير', '3': 'مارس', '4': 'أبريل', '5': 'مايو', '6': 'يونيو', '7': 'يوليو', '8': 'أغسطس', '9': 'سبتمبر', '10': 'أكتوبر', '11': 'نوفمبر', '12': 'ديسمبر'};

const _common = [_Field('description', 'الوصف (اختياري)', _Kind.longText, max: 1000)];

const _detailFields = <String, List<_Field>>{
  'real_estate': [
    ..._common,
    _Field('location', 'الموقع أو العنوان', _Kind.text, max: 200, group: 'الموقع'),
    _Field('district', 'المنطقة', _Kind.text, max: 80, group: 'الموقع'),
    _Field('city', 'المدينة', _Kind.text, max: 80, group: 'الموقع'),
    _Field('governorate', 'المحافظة', _Kind.text, max: 80, group: 'الموقع'),
    _Field('area', 'المساحة', _Kind.decimal, group: 'المشروع والوحدة'),
    _Field('areaUnit', 'وحدة المساحة', _Kind.choice, choices: areaUnitLabels, group: 'المشروع والوحدة'),
    _Field('project', 'اسم المشروع', _Kind.text, group: 'المشروع والوحدة'),
    _Field('developer', 'المطور العقاري', _Kind.text, group: 'المشروع والوحدة'),
    _Field('building', 'رقم العمارة', _Kind.text, max: 40, group: 'المشروع والوحدة'),
    _Field('unit', 'رقم الوحدة', _Kind.text, max: 40, group: 'المشروع والوحدة'),
    _Field('floor', 'الدور', _Kind.text, max: 20, group: 'المشروع والوحدة'),
    _Field('rooms', 'عدد الغرف', _Kind.whole, group: 'المشروع والوحدة'),
    _Field('bathrooms', 'عدد الحمامات', _Kind.whole, group: 'المشروع والوحدة'),
    _Field('finishing', 'التشطيب', _Kind.choice, choices: finishingLabels, group: 'المشروع والوحدة'),
    _Field('propertyStatus', 'حالة العقار', _Kind.choice, choices: propertyStatusLabels, group: 'التعاقد والاستلام'),
    _Field('contractDate', 'تاريخ التعاقد', _Kind.date, group: 'التعاقد والاستلام'),
    _Field('expectedDelivery', 'الاستلام المتوقع', _Kind.date, group: 'التعاقد والاستلام'),
    _Field('actualDelivery', 'الاستلام الفعلي', _Kind.date, group: 'التعاقد والاستلام'),
  ],
  'vehicle': [..._common, _Field('make', 'الماركة', _Kind.text, max: 60), _Field('model', 'الموديل', _Kind.text, max: 60), _Field('year', 'سنة الصنع', _Kind.whole), _Field('mileage', 'عدد الكيلومترات', _Kind.whole)],
  'business': [..._common, _Field('location', 'الموقع أو العنوان', _Kind.text, max: 200), _Field('businessType', 'نوع النشاط', _Kind.text, max: 80)],
  'other': [
    ..._common,
    _Field('customType', 'اسم النوع', _Kind.text, max: 60),
    _Field('location', 'الموقع أو العنوان', _Kind.text, max: 200),
    _Field('brand', 'الماركة', _Kind.text, max: 80),
    _Field('model', 'الموديل', _Kind.text, max: 80),
    _Field('serialNumber', 'الرقم التسلسلي', _Kind.text, max: 80),
    _Field('acquisition', 'تفاصيل الاقتناء', _Kind.text, max: 200),
  ],
  'time_share': [
    ..._common,
    _Field('resort', 'المنتجع أو القرية السياحية', _Kind.text, group: 'المنتجع والوحدة'),
    _Field('location', 'الموقع أو العنوان', _Kind.text, max: 200, group: 'المنتجع والوحدة'),
    _Field('unitName', 'اسم الوحدة أو الشاليه', _Kind.text, max: 80, group: 'المنتجع والوحدة'),
    _Field('unitNumber', 'رقم الوحدة', _Kind.text, max: 40, group: 'المنتجع والوحدة'),
    _Field('maxPersons', 'عدد الأفراد المسموح بهم', _Kind.whole, group: 'الاشتراك ومواعيد الاستخدام'),
    _Field('usageAmount', 'مدة الاستخدام سنوياً', _Kind.whole, group: 'الاشتراك ومواعيد الاستخدام'),
    _Field('usageUnit', 'الوحدة', _Kind.choice, choices: _usageUnitLabels, group: 'الاشتراك ومواعيد الاستخدام'),
    _Field('ownershipStart', 'بداية الملكية', _Kind.date, group: 'الاشتراك ومواعيد الاستخدام'),
    _Field('ownershipEnd', 'نهاية الملكية (اختياري)', _Kind.date, group: 'الاشتراك ومواعيد الاستخدام'),
    _Field('maintenanceUsed', 'الصيانة عند الاستخدام', _Kind.money, group: 'الصيانة السنوية'),
    _Field('maintenanceUnused', 'الصيانة بدون استخدام', _Kind.money, group: 'الصيانة السنوية'),
    _Field('maintenanceDueMonth', 'شهر الاستحقاق', _Kind.choice, choices: _months, group: 'الصيانة السنوية'),
    _Field('maintenanceDueDay', 'يوم الاستحقاق (اختياري)', _Kind.whole, group: 'الصيانة السنوية'),
  ],
};

String? _shown(BuildContext context, _Field f, Object? v) {
  if (v == null || (v is String && v.isEmpty)) return null;
  return switch (f.kind) {
    _Kind.choice => context.t(f.choices?['$v'] ?? '$v'),
    _Kind.date => context.longDate(parseDay('$v')),
    _Kind.money => moneyLabel(context, Money.parse('$v')),
    _ => '$v',
  };
}

/// The asset's details that are filled in, grouped, with «تعديل التفاصيل».
class AssetDetailsCard extends StatelessWidget {
  const AssetDetailsCard({super.key, required this.asset});

  final AssetItem asset;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fields = _detailFields[asset.category] ?? _common;
    final shown = [for (final f in fields) if (_shown(context, f, asset.details[f.key]) != null) (f, _shown(context, f, asset.details[f.key])!)];
    final periods = (asset.details['periods'] as List?) ?? const [];
    final heirs = (asset.details['beneficiaries'] as List?) ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeading(context.t('التفاصيل'), action: TextButton.icon(onPressed: () => openForm(context, AssetDetailsFormScreen(asset: asset)), icon: const Icon(LucideIcons.pencil, size: 15), label: Text(context.t('تعديل التفاصيل')))),
      if (shown.isEmpty && periods.isEmpty && heirs.isEmpty)
        Text(context.t('لم تُضف تفاصيل بعد: المساحة والموقع والمشروع وغيرها.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final (f, v) in shown) FigureRow(label: context.t(f.label), value: Text(f.key == 'area' && asset.details['areaUnit'] != null ? '$v ${context.t(areaUnitLabels[asset.details['areaUnit']] ?? '')}' : v, textAlign: TextAlign.end)),
          for (final pr in periods.cast<Map>()) FigureRow(label: (pr['label'] as String?) ?? context.t('فترة استخدام'), value: Text('${pr['from']} → ${pr['to']}', textDirection: TextDirection.ltr)),
          for (final h in heirs.cast<Map>()) FigureRow(label: h['name'] as String, hint: h['relation'] as String?, value: Text(h['sharePercent'] == null ? '—' : '${h['sharePercent']}%')),
        ]),
    ]);
  }
}

/// Every detail of the asset's category; saved with the rest of the asset unchanged (PUT /assets/:id).
class AssetDetailsFormScreen extends StatefulWidget {
  const AssetDetailsFormScreen({super.key, required this.asset});

  final AssetItem asset;

  @override
  State<AssetDetailsFormScreen> createState() => _AssetDetailsFormScreenState();
}

class _AssetDetailsFormScreenState extends State<AssetDetailsFormScreen> with FormStateKit {
  late final List<_Field> _fields = _detailFields[widget.asset.category] ?? _common;
  late final Map<String, TextEditingController> _text = {
    for (final f in _fields)
      if (f.kind != _Kind.choice && f.kind != _Kind.date) f.key: TextEditingController(text: widget.asset.details[f.key] == null ? '' : (f.kind == _Kind.money ? plainAmount(Money.parse('${widget.asset.details[f.key]}')) : '${widget.asset.details[f.key]}')),
  };
  late final Map<String, String?> _choice = {for (final f in _fields) if (f.kind == _Kind.choice) f.key: widget.asset.details[f.key]?.toString()};
  late final Map<String, DateTime?> _date = {for (final f in _fields) if (f.kind == _Kind.date) f.key: widget.asset.details[f.key] == null ? null : parseDay('${widget.asset.details[f.key]}')};
  late final List<({TextEditingController label, TextEditingController from, TextEditingController to})> _periods = [
    for (final p in ((widget.asset.details['periods'] as List?) ?? const []).cast<Map>()) (label: TextEditingController(text: p['label'] as String? ?? ''), from: TextEditingController(text: p['from'] as String? ?? ''), to: TextEditingController(text: p['to'] as String? ?? '')),
  ];
  late final List<({TextEditingController name, TextEditingController relation, TextEditingController share})> _heirs = [
    for (final h in ((widget.asset.details['beneficiaries'] as List?) ?? const []).cast<Map>())
      (name: TextEditingController(text: h['name'] as String? ?? ''), relation: TextEditingController(text: h['relation'] as String? ?? ''), share: TextEditingController(text: h['sharePercent']?.toString() ?? '')),
  ];

  bool get _timeShare => widget.asset.category == 'time_share';

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    for (final p in _periods) {
      p.label.dispose();
      p.from.dispose();
      p.to.dispose();
    }
    for (final h in _heirs) {
      h.name.dispose();
      h.relation.dispose();
      h.share.dispose();
    }
    super.dispose();
  }

  void _save() {
    final a = widget.asset;
    final found = <String, String>{};
    final details = <String, Object?>{...a.details};
    for (final f in _fields) {
      switch (f.kind) {
        case _Kind.choice:
          details[f.key] = _choice[f.key];
        case _Kind.date:
          details[f.key] = _date[f.key] == null ? null : isoDay(_date[f.key]!);
        case _Kind.whole:
          final t = _text[f.key]!.text.trim();
          if (t.isNotEmpty && int.tryParse(t) == null) found[f.key] = 'قيمة غير صالحة';
          details[f.key] = t.isEmpty ? null : int.tryParse(t);
        case _Kind.decimal || _Kind.money:
          final t = _text[f.key]!.text.trim();
          if (t.isNotEmpty && !amountOk(t, allowZero: f.kind == _Kind.money)) found[f.key] = 'قيمة غير صالحة';
          details[f.key] = t.isEmpty ? null : t;
        case _Kind.text || _Kind.longText:
          final t = _text[f.key]!.text.trim();
          details[f.key] = t.isEmpty ? null : t;
      }
    }
    if (_timeShare) {
      final md = RegExp(r'^(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$');
      for (var i = 0; i < _periods.length; i++) {
        if (!md.hasMatch(_periods[i].from.text.trim()) || !md.hasMatch(_periods[i].to.text.trim())) found['periods.$i'] = 'اختر اليوم والشهر';
      }
      details['periods'] = [for (final p in _periods) {'label': p.label.text.trim().isEmpty ? null : p.label.text.trim(), 'from': p.from.text.trim(), 'to': p.to.text.trim()}];
      for (var i = 0; i < _heirs.length; i++) {
        if (_heirs[i].name.text.trim().isEmpty) found['beneficiaries.$i'] = 'هذا الحقل مطلوب';
      }
      details['beneficiaries'] = [
        for (final h in _heirs) {'name': h.name.text.trim(), 'relation': h.relation.text.trim().isEmpty ? null : h.relation.text.trim(), 'sharePercent': h.share.text.trim().isEmpty ? null : h.share.text.trim(), 'notes': null},
      ];
    }
    if (invalid(found)) return;
    final body = {
      'category': a.category,
      'subtype': a.subtype,
      'name': a.name,
      'purchaseDate': a.purchaseDate == null ? null : isoDay(a.purchaseDate!),
      'purchasePrice': a.purchasePrice?.toString(),
      'ownershipPercent': a.ownershipPercent,
      'includeInNetWorth': a.includeInNetWorth,
      'incomeSourceId': a.incomeSourceId,
      'notes': a.notes,
      'valueBasis': a.valueBasis,
      'details': details,
    };
    submit(() => Repos.of(context).wealth.updateAsset(a.id, body), 'تم حفظ التفاصيل');
  }

  Widget _input(_Field f) => switch (f.kind) {
        _Kind.choice => ChoiceGroup(label: context.t(f.label), error: err('details.${f.key}') ?? err(f.key), children: [
            ChoicePill(label: context.t('بدون'), selected: _choice[f.key] == null, onTap: () => setState(() => (_choice[f.key] = null, dirty = true))),
            for (final c in f.choices!.entries) ChoicePill(label: context.t(c.value), selected: _choice[f.key] == c.key, onTap: () => setState(() => (_choice[f.key] = c.key, dirty = true))),
          ]),
        _Kind.date => OptionalDateChoice(label: context.t(f.label), value: _date[f.key], onChanged: (d) => setState(() => (_date[f.key] = d, dirty = true))),
        _Kind.money => MoneyField(label: context.t(f.label), controller: _text[f.key]!, error: err(f.key) ?? err('details.${f.key}'), onChanged: (_) => touch()),
        _ => MallyTextField(
            label: context.t(f.label),
            controller: _text[f.key]!,
            maxLength: f.kind == _Kind.text || f.kind == _Kind.longText ? f.max : null,
            maxLines: f.kind == _Kind.longText ? 3 : 1,
            ltr: f.kind == _Kind.whole || f.kind == _Kind.decimal,
            keyboardType: f.kind == _Kind.whole ? TextInputType.number : (f.kind == _Kind.decimal ? const TextInputType.numberWithOptions(decimal: true) : null),
            error: err(f.key) ?? err('details.${f.key}'),
            onChanged: (_) => touch(),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    String? lastGroup;
    final children = <Widget>[];
    for (final f in _fields) {
      if (f.group != null && f.group != lastGroup) {
        lastGroup = f.group;
        children.add(PageHeading(context.t(f.group!)));
      }
      children.add(FormSection(top: 10, child: _input(f)));
    }
    return FormPage(
      title: context.t('تفاصيل الأصل'),
      saveLabel: context.t('حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: _save,
      children: [
        Text(widget.asset.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
        ...children,
        if (_timeShare) ...[
          PageHeading(context.t('فترات الاستخدام'), action: _periods.length >= 12 ? null : TextButton.icon(onPressed: () => setState(() => _periods.add((label: TextEditingController(), from: TextEditingController(), to: TextEditingController()))), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('إضافة')))),
          for (var i = 0; i < _periods.length; i++)
            GlassSurface(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Row(children: [
                  Expanded(child: MallyTextField(label: context.t('الاسم'), controller: _periods[i].label, maxLength: 60, onChanged: (_) => touch())),
                  IconButton(tooltip: context.t('حذف'), icon: Icon(LucideIcons.trash2, size: 17, color: p.expense), onPressed: () => setState(() => (_periods.removeAt(i), dirty = true))),
                ]),
                Row(children: [
                  Expanded(child: MallyTextField(label: context.t('من (شهر-يوم)'), controller: _periods[i].from, ltr: true, hint: '07-01', onChanged: (_) => touch())),
                  const SizedBox(width: 8),
                  Expanded(child: MallyTextField(label: context.t('إلى (شهر-يوم)'), controller: _periods[i].to, ltr: true, hint: '07-07', onChanged: (_) => touch())),
                ]),
                if (errors['periods.$i'] != null) Text(context.t(errors['periods.$i']!), style: TextStyle(fontSize: 12, color: p.expense)),
              ]),
            ),
          PageHeading(context.t('المستفيدون والتوريث'), action: _heirs.length >= 20 ? null : TextButton.icon(onPressed: () => setState(() => _heirs.add((name: TextEditingController(), relation: TextEditingController(), share: TextEditingController()))), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('إضافة')))),
          for (var i = 0; i < _heirs.length; i++)
            GlassSurface(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                Row(children: [
                  Expanded(child: MallyTextField(label: context.t('الاسم'), controller: _heirs[i].name, maxLength: 80, error: errors['beneficiaries.$i'] == null ? null : context.t(errors['beneficiaries.$i']!), onChanged: (_) => touch())),
                  IconButton(tooltip: context.t('حذف'), icon: Icon(LucideIcons.trash2, size: 17, color: p.expense), onPressed: () => setState(() => (_heirs.removeAt(i), dirty = true))),
                ]),
                Row(children: [
                  Expanded(child: MallyTextField(label: context.t('صلة القرابة'), controller: _heirs[i].relation, maxLength: 60, onChanged: (_) => touch())),
                  const SizedBox(width: 8),
                  SizedBox(width: 110, child: MallyTextField(label: context.t('النسبة %'), controller: _heirs[i].share, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => touch())),
                ]),
              ]),
            ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- documents

String _size(int bytes) => bytes >= 1024 * 1024 ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB' : '${(bytes / 1024).ceil()} KB';

/// «المستندات والعقد»: the asset's files — upload (PDF or image, 2 MB), open, delete.
class AssetDocumentsSection extends StatefulWidget {
  const AssetDocumentsSection({super.key, required this.assetId, required this.documents});

  final int assetId;
  final List<AssetDocument> documents;

  @override
  State<AssetDocumentsSection> createState() => _AssetDocumentsSectionState();
}

class _AssetDocumentsSectionState extends State<AssetDocumentsSection> {
  bool _busy = false;

  Future<void> _upload() async {
    final repos = Repos.of(context);
    try {
      final f = await FileActions.instance.pick(types: const ['application/pdf', 'image/png', 'image/jpeg', 'image/webp'], maxSide: 2400, maxBytes: 1900 * 1024);
      if (f == null || !mounted) return;
      if (f.bytes.length > 2 * 1024 * 1024) return showProblem(context, context.t('الملف كبير — 2 ميجابايت على الأكثر'));
      setState(() => _busy = true);
      await repos.parity.assets.addDocument(widget.assetId, name: f.name.length > 120 ? f.name.substring(0, 120) : f.name, type: f.mimeType, bytes: f.bytes);
      repos.changed();
      if (mounted) showDone(context, context.t('تم رفع المستند'));
    } on FileActionFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.fields.values.firstOrNull ?? e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(AssetDocument d) async {
    final repo = Repos.of(context).parity.assets;
    try {
      final file = await repo.document(widget.assetId, d.id);
      final name = await FileActions.instance.stash(file);
      final ok = await FileActions.instance.open(name, d.contentType);
      if (!ok) await FileActions.instance.share(name, d.contentType, title: d.name);
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } on FileActionFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.assets;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeading(
        context.t('المستندات والعقد'),
        action: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : TextButton.icon(onPressed: _upload, icon: const Icon(LucideIcons.upload, size: 15), label: Text(context.t('رفع مستند'))),
      ),
      if (widget.documents.isEmpty)
        Text(context.t('لا توجد مستندات'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final d in widget.documents)
            InkWell(
              onTap: () => _open(d),
              child: FigureRow(
                label: d.name,
                hint: [_size(d.size), if (d.createdAt != null) context.longDate(d.createdAt!)].join(' · '),
                value: IconButton(
                  tooltip: context.t('حذف'),
                  icon: Icon(LucideIcons.trash2, size: 16, color: p.expense),
                  onPressed: () async {
                    if (!await confirmAction(context, title: context.t('حذف المستند'), message: d.name, confirmLabel: context.t('حذف'))) return;
                    if (context.mounted) await runAction(context, () => repo.deleteDocument(widget.assetId, d.id), 'تم حذف المستند');
                  },
                ),
              ),
            ),
        ]),
    ]);
  }
}

// ---------------------------------------------------------------- timeline notes

class AssetNotesSection extends StatelessWidget {
  const AssetNotesSection({super.key, required this.assetId, required this.notes});

  final int assetId;
  final List<AssetNote> notes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.assets;
    final sorted = [...notes]..sort((a, b) => b.date.compareTo(a.date));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeading(context.t('سجل المتابعة'), action: TextButton.icon(onPressed: () => openForm(context, AssetNoteFormScreen(assetId: assetId)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('إضافة')))),
      if (sorted.isEmpty)
        Text(context.t('سجّل ما يحدث للأصل بتاريخه: زيارة، تسليم، صيانة، عرض سعر.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final n in sorted)
            FigureRow(
              label: n.text,
              hint: context.longDate(n.date),
              value: IconButton(
                tooltip: context.t('حذف'),
                icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                onPressed: () async {
                  if (!await confirmAction(context, title: context.t('حذف'), message: n.text, confirmLabel: context.t('حذف'))) return;
                  if (context.mounted) await runAction(context, () => repo.deleteNote(assetId, n.id), 'تم الحذف');
                },
              ),
            ),
        ]),
    ]);
  }
}

class AssetNoteFormScreen extends StatefulWidget {
  const AssetNoteFormScreen({super.key, required this.assetId});

  final int assetId;

  @override
  State<AssetNoteFormScreen> createState() => _AssetNoteFormScreenState();
}

class _AssetNoteFormScreenState extends State<AssetNoteFormScreen> with FormStateKit {
  final _text = TextEditingController();
  DateTime _date = today();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تحديث جديد'),
        saveLabel: context.t('إضافة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_text.text.trim().isEmpty) 'text': 'هذا الحقل مطلوب'})) return;
          submit(() => Repos.of(context).parity.assets.addNote(widget.assetId, date: isoDay(_date), text: _text.text.trim()), 'تمت الإضافة');
        },
        children: [
          PickDate(label: context.t('التاريخ'), value: _date, onChanged: (d) => setState(() => _date = d)),
          FormSection(child: MallyTextField(label: context.t('التحديث'), controller: _text, maxLines: 4, maxLength: 2000, error: err('text'), onChanged: (_) => touch())),
        ],
      );
}

// ---------------------------------------------------------------- Time Share years

/// «الصيانة السنوية» by year: will you use the unit (the maintenance follows
/// the choice), an amount of your own, its due date — and a new year.
class TimeShareYearsSection extends StatelessWidget {
  const TimeShareYearsSection({super.key, required this.asset, required this.years});

  final AssetItem asset;
  final List<TimeShareYear> years;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.assets;
    final next = years.isEmpty ? DateTime.now().year : years.map((y) => y.year).reduce((a, b) => a > b ? a : b) + 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHeading(
        context.t('صيانة التايم شير حسب السنة'),
        action: asset.status == 'owned' ? TextButton.icon(onPressed: () => openForm(context, TimeShareYearFormScreen(asset: asset, year: next)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('سنة'))) : null,
      ),
      Text(context.t('كل سنة: هتستخدم الوحدة ولا لا — وقيمة صيانتها بحسب اختيارك. كل سنة تحتفظ بقيمتها.'), style: TextStyle(fontSize: 12, color: p.textFaint)),
      const SizedBox(height: 8),
      if (years.isEmpty)
        Text(context.t('لا توجد سنوات مسجلة'), style: TextStyle(fontSize: 12.5, color: p.textMuted))
      else
        FigureCard(children: [
          for (final y in years)
            InkWell(
              onTap: asset.status == 'owned' ? () => openForm(context, TimeShareYearFormScreen(asset: asset, year: y.year, existing: y)) : null,
              child: FigureRow(
                label: '${y.year}',
                hint: [
                  context.t(y.willUse == null ? 'لم يُحدد الاستخدام' : y.willUse! ? 'سيُستخدم' : 'لن يُستخدم'),
                  context.longDate(y.dueDate),
                  if (y.overrideAmount != null) context.t('مبلغ يدوي'),
                  if ((y.notes ?? '').isNotEmpty) y.notes!,
                ].join(' · '),
                value: Row(mainAxisSize: MainAxisSize.min, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [SignedMoney(y.amount), Text(context.t('المتبقي {0}', [moneyLabel(context, y.remaining)]), style: TextStyle(fontSize: 11, color: p.textFaint))]),
                  if (asset.status == 'owned' && y.paid.isZero)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: context.t('حذف سنة'),
                      icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                      onPressed: () async {
                        if (!await confirmAction(context, title: context.t('حذف سنة'), message: '${y.year}', confirmLabel: context.t('حذف'))) return;
                        if (context.mounted) await runAction(context, () => repo.deleteTimeShareYear(asset.id, y.year), 'تم الحذف');
                      },
                    ),
                ]),
              ),
            ),
        ]),
    ]);
  }
}

class TimeShareYearFormScreen extends StatefulWidget {
  const TimeShareYearFormScreen({super.key, required this.asset, required this.year, this.existing});

  final AssetItem asset;
  final int year;
  final TimeShareYear? existing;

  @override
  State<TimeShareYearFormScreen> createState() => _TimeShareYearFormScreenState();
}

class _TimeShareYearFormScreenState extends State<TimeShareYearFormScreen> with FormStateKit {
  late int _year = widget.year;
  late bool? _willUse = widget.existing?.willUse;
  late final _override = TextEditingController(text: widget.existing?.overrideAmount == null ? '' : plainAmount(widget.existing!.overrideAmount!));
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late DateTime? _due = widget.existing?.dueDate;

  @override
  void dispose() {
    _override.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.asset.details;
    final used = d['maintenanceUsed'] == null ? null : Money.parse('${d['maintenanceUsed']}');
    final unused = d['maintenanceUnused'] == null ? null : Money.parse('${d['maintenanceUnused']}');
    return FormPage(
      title: context.t('سنة {0}', [_year]),
      saveLabel: context.t('حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({if (_override.text.trim().isNotEmpty && !amountOk(_override.text, allowZero: true)) 'overrideAmount': 'أدخل مبلغاً صحيحاً'})) return;
        submit(
          () => Repos.of(context).parity.assets.setTimeShareYear(
                widget.asset.id,
                year: _year,
                willUse: _willUse,
                overrideAmount: _override.text.trim().isEmpty ? null : _override.text.trim(),
                dueDate: _due == null ? null : isoDay(_due!),
                notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
              ),
          'تم الحفظ',
        );
      },
      children: [
        if (widget.existing == null)
          ChoiceGroup(label: context.t('السنة'), error: err('year'), children: [
            for (var y = DateTime.now().year - 1; y <= DateTime.now().year + 5; y++) ChoicePill(label: '$y', selected: _year == y, onTap: () => setState(() => _year = y)),
          ]),
        FormSection(
          child: ChoiceGroup(label: context.t('الاستخدام'), children: [
            ChoicePill(label: context.t('لم يُحدد بعد'), selected: _willUse == null, onTap: () => setState(() => (_willUse = null, dirty = true))),
            ChoicePill(label: '${context.t('سأستخدمها')}${used == null ? '' : ' · ${moneyLabel(context, used)}'}', selected: _willUse == true, onTap: () => setState(() => (_willUse = true, dirty = true))),
            ChoicePill(label: '${context.t('لن أستخدمها')}${unused == null ? '' : ' · ${moneyLabel(context, unused)}'}', selected: _willUse == false, onTap: () => setState(() => (_willUse = false, dirty = true))),
          ]),
        ),
        FormSection(child: MoneyField(label: context.t('قيمة يدوية (اختياري)'), controller: _override, error: err('overrideAmount'), onChanged: (_) => touch())),
        FormSection(child: OptionalDateChoice(label: context.t('تاريخ الاستحقاق'), value: _due, error: err('dueDate'), onChanged: (v) => setState(() => (_due = v, dirty = true)))),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 300, onChanged: (_) => touch())),
        FormSection(child: Notice(text: context.t('المبلغ يُضاف لخطة الدفع كصيانة مستحقة؛ لم يُحدد = يُخطط بصيانة الاستخدام (الأعلى).'))),
      ],
    );
  }
}
