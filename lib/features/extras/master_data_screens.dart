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
import '../../ui/widgets/surfaces.dart';
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, moneyLabel, runAction;
import 'extras_kit.dart';

// «تصنيفاتك ومصادر دخلك» (web Settings → التصنيفات / مصادر الدخل): every category and
// income source with its status (active, paused, archived), how often it is used, and the
// form to add or change one. A used item is archived, never deleted, so history stays right.

const categoryKinds = {'essential': 'أساسي', 'lifestyle': 'نمط حياة', 'obligation': 'التزامات', 'other': 'أخرى'};
const incomeSourceTypes = {'salary': 'مرتب', 'freelance': 'عمل حر', 'family': 'من الأهل', 'business': 'نشاط تجاري', 'investment': 'عائد استثمار', 'rental': 'إيجار', 'other': 'أخرى'};
const masterStatuses = {'active': 'نشط', 'inactive': 'موقوف', 'archived': 'مؤرشف'};

/// The web ColorPicker's palette.
const categoryPalette = ['#0f766e', '#2563eb', '#7c3aed', '#db2777', '#dc2626', '#ea580c', '#ca8a04', '#16a34a', '#0891b2', '#92400e', '#475569', '#64748b'];

class MasterDataScreen extends StatefulWidget {
  const MasterDataScreen({super.key, this.incomeSources = false});

  /// Opens on the income sources tab.
  final bool incomeSources;

  @override
  State<MasterDataScreen> createState() => _MasterDataScreenState();
}

class _MasterDataScreenState extends State<MasterDataScreen> {
  late String _resource = widget.incomeSources ? 'income-sources' : 'categories';
  String _status = 'current';

  bool get _categories => _resource == 'categories';

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('تصنيفاتك ومصادر دخلك'),
      actions: [
        IconButton(
          tooltip: context.t(_categories ? 'تصنيف جديد' : 'مصدر دخل جديد'),
          icon: const Icon(LucideIcons.plus),
          onPressed: () => openExtraForm(context, _categories ? const CategoryFormScreen() : const IncomeSourceFormScreen()),
        ),
      ],
      body: ServerView<List<Json>>(
        reloadKey: _resource,
        load: () => repo.master(_resource),
        builder: (context, rows, _) {
          final p = context.palette;
          final shown = [
            for (final r in rows)
              if (_status == 'all' || (_status == 'current' ? r.text('status') != 'archived' : r.text('status') == _status)) r,
          ];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Segmented<String>(
              options: [('categories', context.t('التصنيفات')), ('income-sources', context.t('مصادر الدخل'))],
              value: _resource,
              onChanged: (v) => setState(() => _resource = v),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (v, l) in [('current', 'الحالية'), ('active', 'نشط'), ('inactive', 'موقوف'), ('archived', 'مؤرشف'), ('all', 'الكل')])
                  Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoicePill(label: context.t(l), selected: _status == v, onTap: () => setState(() => _status = v))),
              ]),
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              EmptyCard(icon: _categories ? LucideIcons.tags : LucideIcons.briefcase, title: context.t('لا توجد عناصر بهذه الحالة'), text: context.t('غيّر عامل التصفية لعرض عناصر أخرى.'))
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.divider),
                    _MasterRow(resource: _resource, row: shown[i]),
                  ],
                ]),
              ),
            const SizedBox(height: 10),
            Text(
              context.t('العنصر المستخدم في عمليات يُؤرشف بدل حذفه، فيبقى تاريخك صحيحاً. الموقوف يظهر في التقارير ولا يُختار لعمليات جديدة.'),
              style: TextStyle(fontSize: 12, height: 1.5, color: p.textFaint),
            ),
          ]);
        },
      ),
    );
  }
}

class _MasterRow extends StatelessWidget {
  const _MasterRow({required this.resource, required this.row});

  final String resource;
  final Json row;

  bool get _categories => resource == 'categories';

  Future<void> _menu(BuildContext context) async {
    final repo = Repos.of(context).parity.extras;
    final id = row.intOr('id');
    final status = row.text('status');
    final used = row.intOr('usageCount') > 0;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(row.text('name'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: s.palette.textStrong)),
            const SizedBox(height: 12),
            SheetButton(label: s.t('تعديل'), icon: LucideIcons.pencil, onTap: () => Navigator.pop(s, 'edit')),
            if (status == 'active') SheetButton(label: s.t('إيقاف'), icon: LucideIcons.pause, onTap: () => Navigator.pop(s, 'inactive')),
            if (status != 'active') SheetButton(label: s.t('تفعيل'), icon: LucideIcons.play, onTap: () => Navigator.pop(s, 'active')),
            if (status != 'archived' && !row.flag('isSystem')) SheetButton(label: s.t('أرشفة'), icon: LucideIcons.archive, onTap: () => Navigator.pop(s, 'archived')),
            if (!used && !row.flag('isSystem')) SheetButton(label: s.t('حذف'), icon: LucideIcons.trash2, color: s.palette.expense, onTap: () => Navigator.pop(s, 'delete')),
          ]),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case 'edit':
        await openExtraForm(context, _categories ? CategoryFormScreen(category: row) : IncomeSourceFormScreen(source: row));
      case 'delete':
        if (!await confirmAction(context, title: context.t('حذف'), message: row.text('name'), confirmLabel: context.t('حذف'))) return;
        if (context.mounted) await runAction(context, () => repo.deleteMaster(resource, id), 'تم الحذف');
      default:
        await runAction(context, () => repo.saveMaster(resource, id, {'status': choice}), 'تم الحفظ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = row.text('status');
    final amount = row[_categories ? 'monthlyBudget' : 'expectedMonthlyAmount'] as String?;
    final kind = _categories ? categoryKinds[row.text('kind')] : incomeSourceTypes[row.text('type')];
    final uses = row.intOr('usageCount');
    final hint = [
      if (kind != null) context.t(kind),
      uses == 0 ? context.t('غير مستخدم') : context.t('{0} عملية', [uses]),
      if (amount != null) context.t(_categories ? 'ميزانية {0}' : 'متوقع {0}', [moneyLabel(context, Money.parse(amount))]),
    ].join(' · ');
    return InkWell(
      onTap: () => _menu(context),
      child: Opacity(
        opacity: status == 'archived' ? 0.6 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(children: [
            _categories
                ? Container(width: 14, height: 14, decoration: BoxDecoration(color: hexColor(row.text('color')), shape: BoxShape.circle))
                : Icon(LucideIcons.briefcase, size: 16, color: p.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(row.text('name'), overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text))),
                  if (row.flag('isSystem')) ...[const SizedBox(width: 6), Icon(LucideIcons.lock, size: 12, color: p.textFaint)],
                ]),
                const SizedBox(height: 2),
                Text(hint, style: TextStyle(fontSize: 12, color: p.textFaint)),
              ]),
            ),
            if (status != 'active')
              DotBadge(
                label: context.t(masterStatuses[status] ?? status),
                background: status == 'inactive' ? p.warningSoft : p.neutralSoft,
                foreground: status == 'inactive' ? p.warning : p.textMuted,
              ),
            const SizedBox(width: 4),
            Icon(LucideIcons.ellipsisVertical, size: 18, color: p.textFaint),
          ]),
        ),
      ),
    );
  }
}

/// A category (web CategoryFormModal): name, monthly budget, kind and colour.
class CategoryFormScreen extends StatefulWidget {
  const CategoryFormScreen({super.key, this.category});

  final Json? category;

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> with FormSaving {
  late final Json? _c = widget.category;
  late final _name = TextEditingController(text: _c?.text('name') ?? '');
  late final _budget = TextEditingController(text: _c?['monthlyBudget'] as String? ?? '');
  late String _kind = _c?.text('kind', 'essential') ?? 'essential';
  late String _color = _c?.text('color', '#0f766e') ?? '#0f766e';

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  void _save() {
    final c = _c;
    final body = <String, Object?>{
      if (c == null || !c.flag('isSystem')) 'name': _name.text.trim(),
      'monthlyBudget': amountText(_budget.text).isEmpty ? null : amountText(_budget.text),
      'kind': _kind,
      'color': _color,
    };
    final repo = Repos.of(context).parity.extras;
    submit(
      () => repo.saveMaster('categories', c?.intOr('id'), body),
      c == null ? 'تمت إضافة التصنيف' : 'تم حفظ التصنيف',
      local: {if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final system = _c?.flag('isSystem') ?? false;
    return FormPage(
      title: context.t(_c == null ? 'تصنيف جديد' : 'تعديل التصنيف'),
      saveLabel: context.t(_c == null ? 'إضافة التصنيف' : 'حفظ التعديلات'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: _save,
      children: [
        MallyTextField(
          label: context.t('اسم التصنيف'),
          controller: _name,
          maxLength: 60,
          enabled: !system,
          hint: context.t(system ? 'تصنيف نظام — لا يمكن تغيير اسمه' : 'مثال: بنزين، أكل، قهوة'),
          error: err('name'),
          onChanged: (_) => touch(),
        ),
        FormSection(child: MoneyField(label: context.t('الميزانية الشهرية'), controller: _budget, hint: context.t('اختياري'), error: err('monthlyBudget'), onChanged: (_) => touch())),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('اتركها فارغة إذا لم تكن هناك ميزانية لهذا التصنيف'), style: TextStyle(fontSize: 12, color: context.palette.textFaint))),
        FormSection(
          child: ChoiceGroup(label: context.t('نوع المصروف'), error: err('kind'), children: [
            for (final e in categoryKinds.entries) ChoicePill(label: context.t(e.value), selected: _kind == e.key, onTap: () => setState(() => _kind = e.key)),
          ]),
        ),
        FormSection(label: context.t('اللون'), child: ColorChoices(value: _color, colors: categoryPalette, onChanged: (c) => setState(() => _color = c))),
        FormSection(
          child: _c == null
              ? Text(context.t('بعد إضافة التصنيف تقدر تضيف له تصنيفات فرعية من «تعديل».'), style: TextStyle(fontSize: 12.5, color: context.palette.textMuted))
              : SubcategoriesSection(category: _c, color: hexColor(_color)),
        ),
      ],
    );
  }
}

/// «التصنيفات الفرعية» of a category (web Subcategories): each one with its own monthly budget; add, rename or
/// set its budget, delete (its expenses stay in the category). Saved at once, apart from the category's form.
class SubcategoriesSection extends StatefulWidget {
  const SubcategoriesSection({super.key, required this.category, required this.color});

  final Json category;
  final Color color;

  @override
  State<SubcategoriesSection> createState() => _SubcategoriesSectionState();
}

class _SubcategoriesSectionState extends State<SubcategoriesSection> {
  late List<Json> _subs = widget.category.list('subcategories');
  bool _busy = false;

  Future<void> _run(Future<Json> Function() call, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    final repos = Repos.of(context);
    try {
      final category = await call();
      repos.changed();
      if (!mounted) return;
      setState(() => _subs = category.list('subcategories'));
      showDone(context, context.t(done));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.fields.values.firstOrNull ?? e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([Json? sub]) async {
    final result = await showModalBottomSheet<(String, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _SubcategorySheet(sub: sub),
    );
    if (result == null || !mounted) return;
    final repo = Repos.of(context).parity.extras;
    final (name, budget) = result;
    if (sub == null) {
      await _run(() => repo.addSubcategory(widget.category.intOr('id'), name: name, monthlyBudget: budget), context.t('تمت إضافة «{0}»', [name]));
    } else {
      await _run(() => repo.saveSubcategory(sub.intOr('id'), name: name, monthlyBudget: budget), 'تم حفظ التصنيف الفرعي');
    }
  }

  Future<void> _delete(Json sub) async {
    final used = sub.intOr('usageCount');
    final ok = await confirmAction(
      context,
      title: context.t('حذف «{0}»', [sub.text('name')]),
      message: used > 0 ? context.t('{0} من المصروفات عليه هتفضل في التصنيف الرئيسي من غير تصنيف فرعي.', [used]) : context.t('مفيش مصروفات عليه.'),
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !mounted) return;
    await _run(() => Repos.of(context).parity.extras.deleteSubcategory(sub.intOr('id')), context.t('تم حذف «{0}»', [sub.text('name')]));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('التصنيفات الفرعية'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 2),
        Text(context.t('اختيارية. يمكن أن تبقى المعاملة تحت التصنيف الرئيسي.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 6),
        for (final s in _subs)
          Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.text('name'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                if (s['monthlyBudget'] != null) Text(context.t('ميزانية {0}', [moneyLabel(context, Money.parse('${s['monthlyBudget']}'))]), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
              ]),
            ),
            IconButton(tooltip: context.t('تعديل {0}', [s.text('name')]), onPressed: _busy ? null : () => _edit(s), icon: Icon(LucideIcons.pencil, size: 17, color: p.textMuted)),
            IconButton(tooltip: context.t('حذف {0}', [s.text('name')]), onPressed: _busy ? null : () => _delete(s), icon: Icon(LucideIcons.trash2, size: 17, color: p.expense)),
          ]),
        TextButton.icon(
          onPressed: _busy ? null : () => _edit(),
          icon: Icon(LucideIcons.plus, size: 18, color: p.brandText),
          label: Text(context.t('تصنيف فرعي جديد'), style: TextStyle(fontWeight: FontWeight.w800, color: p.brandText)),
        ),
      ]),
    );
  }
}

/// A subcategory's name and its optional monthly budget; returns them (null: cancelled).
class _SubcategorySheet extends StatefulWidget {
  const _SubcategorySheet({this.sub});

  final Json? sub;

  @override
  State<_SubcategorySheet> createState() => _SubcategorySheetState();
}

class _SubcategorySheetState extends State<_SubcategorySheet> {
  late final _name = TextEditingController(text: widget.sub?.text('name') ?? '');
  late final _budget = TextEditingController(text: widget.sub?['monthlyBudget'] as String? ?? '');
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t(widget.sub == null ? 'تصنيف فرعي جديد' : 'تعديل التصنيف الفرعي'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.palette.textStrong)),
        const SizedBox(height: 14),
        MallyTextField(label: context.t('اسم التصنيف الفرعي'), controller: _name, maxLength: 60, error: _error),
        const SizedBox(height: 8),
        MoneyField(label: context.t('ميزانية شهرية (اختياري)'), controller: _budget),
        const SizedBox(height: 16),
        PrimaryButton(
          label: context.t('حفظ'),
          onPressed: () {
            if (_name.text.trim().isEmpty) return setState(() => _error = context.t('اكتب اسم التصنيف الفرعي'));
            final budget = amountText(_budget.text);
            Navigator.of(context).pop((_name.text.trim(), budget.isEmpty ? null : budget));
          },
        ),
      ]),
    );
  }
}

/// A row of colour swatches; the chosen one ringed.
class ColorChoices extends StatelessWidget {
  const ColorChoices({super.key, required this.value, required this.colors, required this.onChanged, this.colorOf});

  final String value;
  final List<String> colors;
  final ValueChanged<String> onChanged;

  /// How to draw a value (default: it is a "#rrggbb" colour).
  final Color Function(String value)? colorOf;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final c in colors)
        Semantics(
          selected: c == value,
          button: true,
          label: c,
          child: GestureDetector(
            onTap: () => onChanged(c),
            child: Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c == value ? p.textStrong : Colors.transparent, width: 2)),
              child: DecoratedBox(decoration: BoxDecoration(color: colorOf?.call(c) ?? hexColor(c), shape: BoxShape.circle)),
            ),
          ),
        ),
    ]);
  }
}

/// An income source (web IncomeSourceFormModal): name, type, the expected monthly amount and notes.
class IncomeSourceFormScreen extends StatefulWidget {
  const IncomeSourceFormScreen({super.key, this.source});

  final Json? source;

  @override
  State<IncomeSourceFormScreen> createState() => _IncomeSourceFormScreenState();
}

class _IncomeSourceFormScreenState extends State<IncomeSourceFormScreen> with FormSaving {
  late final Json? _s = widget.source;
  late final _name = TextEditingController(text: _s?.text('name') ?? '');
  late final _expected = TextEditingController(text: _s?['expectedMonthlyAmount'] as String? ?? '');
  late final _notes = TextEditingController(text: _s?['notes'] as String? ?? '');
  late String _type = _s?.text('type', 'other') ?? 'other';

  @override
  void dispose() {
    _name.dispose();
    _expected.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final s = _s;
    final body = <String, Object?>{
      if (s == null || !s.flag('isSystem')) 'name': _name.text.trim(),
      'type': _type,
      'expectedMonthlyAmount': amountText(_expected.text).isEmpty ? null : amountText(_expected.text),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    };
    final repo = Repos.of(context).parity.extras;
    submit(
      () => repo.saveMaster('income-sources', s?.intOr('id'), body),
      s == null ? 'تمت إضافة مصدر الدخل' : 'تم حفظ مصدر الدخل',
      local: {if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final system = _s?.flag('isSystem') ?? false;
    return FormPage(
      title: context.t(_s == null ? 'مصدر دخل جديد' : 'تعديل مصدر الدخل'),
      saveLabel: context.t(_s == null ? 'إضافة' : 'حفظ التعديلات'),
      phase: phase,
      dirty: dirty,
      formError: formMessage,
      onSave: _save,
      children: [
        MallyTextField(label: context.t('اسم المصدر'), controller: _name, maxLength: 60, enabled: !system, hint: context.t('مثال: مرتب الشركة، عمل حر'), error: err('name'), onChanged: (_) => touch()),
        FormSection(
          child: ChoiceGroup(label: context.t('النوع'), error: err('type'), children: [
            for (final e in incomeSourceTypes.entries) ChoicePill(label: context.t(e.value), selected: _type == e.key, onTap: () => setState(() => _type = e.key)),
          ]),
        ),
        FormSection(child: MoneyField(label: context.t('المتوقع شهرياً'), controller: _expected, hint: context.t('اختياري'), error: err('expectedMonthlyAmount'), onChanged: (_) => touch())),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 500, error: err('notes'), onChanged: (_) => touch())),
      ],
    );
  }
}

// ---------------------------------------------------------------- transaction tags

const tagColors = ['slate', 'red', 'orange', 'amber', 'green', 'teal', 'blue', 'violet', 'pink'];

/// The dot colour of a tag colour name (web TAG_STYLE, the 500 shade).
Color tagColor(String name) => switch (name) {
      'red' => const Color(0xFFEF4444),
      'orange' => const Color(0xFFF97316),
      'amber' => const Color(0xFFF59E0B),
      'green' => const Color(0xFF22C55E),
      'teal' => const Color(0xFF14B8A6),
      'blue' => const Color(0xFF3B82F6),
      'violet' => const Color(0xFF8B5CF6),
      'pink' => const Color(0xFFEC4899),
      _ => const Color(0xFF64748B),
    };

/// «وسوم العمليات» (web Settings → وسوم العمليات): personal coloured tags for income and
/// expenses. A tag changes no category, amount, balance or report.
class TransactionTagsScreen extends StatelessWidget {
  const TransactionTagsScreen({super.key});

  Future<void> _edit(BuildContext context, Json? tag) => showDialog<void>(context: context, builder: (_) => _TagDialog(tag: tag));

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return PlanningScaffold(
      title: context.t('وسوم العمليات'),
      actions: [IconButton(tooltip: context.t('وسم جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => _edit(context, null))],
      body: ServerView<List<Json>>(
        load: repo.tags,
        builder: (context, tags, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
              context.t('وسوم ملوّنة شخصية لتنظيم الدخل والمصروفات وتصفيتها. لا تغيّر التصنيف أو المبلغ أو أي رصيد أو تقرير.'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
            ),
            const SizedBox(height: 12),
            if (tags.isEmpty)
              EmptyCard(
                icon: LucideIcons.tags,
                title: context.t('لا توجد وسوم بعد'),
                text: context.t('أنشئ وسومك بنفسك، أو ابدأ بالوسوم المقترحة: أساسي، شخصي، عمل، عائلة، قابل للاسترداد، مناسبة.'),
                action: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  OutlinedButton.icon(
                    icon: const Icon(LucideIcons.sparkles, size: 16),
                    label: Text(context.t('إضافة الوسوم المقترحة')),
                    onPressed: () => runAction(context, () => repo.suggestedTags(context.isEnglish ? 'en' : 'ar'), 'تم الحفظ'),
                  ),
                  OutlinedButton.icon(icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('وسم جديد')), onPressed: () => _edit(context, null)),
                ]),
              )
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < tags.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.divider),
                    _TagRow(tag: tags[i], onEdit: () => _edit(context, tags[i])),
                  ],
                ]),
              ),
            const SizedBox(height: 10),
            Text(context.t('{0} من {1} وسماً · يمكن وضع حتى 10 وسوم على العملية الواحدة.', [tags.length, 50]), style: TextStyle(fontSize: 12, color: p.textFaint)),
          ]);
        },
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({required this.tag, required this.onEdit});

  final Json tag;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final uses = tag.intOr('usageCount');
    final color = tagColor(tag.text('color'));
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(tag.text('name'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            uses == 0 ? context.t('غير مستخدم') : '${context.t('{0} عملية', [uses])} · ${context.t('دخل {0} · مصروفات {1}', [tag.intOr('incomeCount'), tag.intOr('expenseCount')])}',
            style: TextStyle(fontSize: 12, color: p.textFaint),
          ),
        ),
        IconButton(tooltip: context.t('تعديل'), icon: Icon(LucideIcons.pencil, size: 16, color: p.textMuted), onPressed: onEdit),
        IconButton(
          tooltip: context.t('حذف'),
          icon: Icon(LucideIcons.trash2, size: 16, color: p.expense),
          onPressed: () async {
            final message = uses == 0
                ? context.t('سيُحذف الوسم «{0}».', [tag.text('name')])
                : context.t('سيُحذف الوسم «{0}» ويُزال من {1} عملية. العمليات نفسها لن تتغير.', [tag.text('name'), uses]);
            if (!await confirmAction(context, title: context.t('حذف الوسم'), message: message, confirmLabel: context.t('حذف'))) return;
            if (context.mounted) await runAction(context, () => Repos.of(context).parity.extras.deleteTag(tag.intOr('id')), 'تم الحذف');
          },
        ),
      ]),
    );
  }
}

class _TagDialog extends StatefulWidget {
  const _TagDialog({this.tag});

  final Json? tag;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  late final _name = TextEditingController(text: widget.tag?.text('name') ?? '');
  late String _color = widget.tag?.text('color', 'blue') ?? 'blue';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = context.t('اكتب اسم الوسم'));
    setState(() => _busy = true);
    final repos = Repos.of(context);
    final done = context.t(widget.tag == null ? 'تم إنشاء الوسم «{0}»' : 'تم تحديث الوسم «{0}»', [name]);
    try {
      await repos.parity.extras.saveTag(widget.tag?.intOr('id'), name: name, color: _color);
      repos.changed();
      if (!mounted) return;
      Navigator.pop(context);
      showDone(context, done);
    } on WriteFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.t(e.fields['name'] ?? e.message);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t(widget.tag == null ? 'وسم جديد' : 'تعديل الوسم')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MallyTextField(label: context.t('اسم الوسم'), controller: _name, maxLength: 30, error: _error, onChanged: (_) => setState(() => _error = null)),
          const SizedBox(height: 12),
          Text(context.t('اللون'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.palette.text)),
          const SizedBox(height: 8),
          ColorChoices(value: _color, colors: tagColors, colorOf: tagColor, onChanged: (c) => setState(() => _color = c)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('إلغاء'))),
        TextButton(onPressed: _busy ? null : _save, child: Text(context.t('حفظ'))),
      ],
    );
  }
}
