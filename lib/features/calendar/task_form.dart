import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/calendar/calendar_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;

/// Adds a task, or edits one; shows the confirmation when it is saved.
Future<void> openTaskForm(BuildContext context, {CalendarTask? task, DateTime? date}) async {
  ScaffoldMessenger.of(context).hideCurrentSnackBar(); // never over the form's save button
  final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => TaskFormScreen(task: task, date: date)));
  if (m != null && context.mounted) showDone(context, m);
}

/// A task (web TaskFormModal): what, when (a date, an optional time and
/// deadline), its kind, priority, repetition, the record it is about, and a reminder.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task, this.date});

  final CalendarTask? task;
  final DateTime? date;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  late final CalendarTask? _t = widget.task;
  late final _title = TextEditingController(text: _t?.title ?? '');
  late final _description = TextEditingController(text: _t?.description ?? '');
  late DateTime _date = _t?.date ?? widget.date ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late String? _time = _t?.time;
  late DateTime? _deadline = _t?.deadline;
  late String _category = _t?.category ?? 'other';
  late String _priority = _t?.priority ?? 'medium';
  late String _recurrence = _t?.recurrence ?? 'none';
  late DateTime? _until = _t?.recurrenceUntil;
  late String? _linkType = _t?.link?.type;
  late int? _linkId = _t?.link?.id;
  late bool _remind = _t?.remind ?? true;
  List<(int, String)>? _options;
  bool _loadingOptions = false;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    if (_linkType != null) WidgetsBinding.instance.addPostFrameCallback((_) => _loadOptions(_linkType!));
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadOptions(String type) async {
    setState(() {
      _loadingOptions = true;
      _options = null;
    });
    try {
      final o = await Repos.of(context).calendar.linkOptions(type);
      if (mounted && _linkType == type) setState(() => _options = o);
    } on WriteFailure {
      if (mounted) setState(() => _options = const []);
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  void _touch() => setState(() {
        _dirty = true;
        _errors = const {};
        _formError = null;
      });

  String? _err(String k) => _errors[k] == null ? null : context.t(_errors[k]!);

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{
      if (_title.text.trim().isEmpty) 'title': 'هذا الحقل مطلوب',
      if (_deadline != null && _deadline!.isBefore(_date)) 'deadline': 'الموعد النهائي لا يسبق تاريخ المهمة',
      if (_recurrence != 'none' && _until != null && _until!.isBefore(_date)) 'recurrenceUntil': 'نهاية التكرار لا تسبق تاريخ المهمة',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final draft = TaskDraft(
      title: _title.text,
      description: _description.text,
      date: _date,
      time: _time,
      deadline: _deadline,
      category: _category,
      priority: _priority,
      recurrence: _recurrence,
      recurrenceUntil: _until,
      linkType: _linkId == null ? null : _linkType,
      linkId: _linkType == null ? null : _linkId,
      remind: _remind,
    );
    final repos = Repos.of(context);
    final done = context.t(_t == null ? 'تمت إضافة المهمة' : 'تم حفظ المهمة');
    try {
      final existing = _t;
      if (existing == null) {
        await repos.calendar.createTask(draft);
      } else {
        await repos.calendar.updateTask(existing.id, draft);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(done);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _phase = ButtonPhase.idle;
        _errors = e.fields;
        _formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FormPage(
      title: context.t(_t == null ? 'مهمة جديدة' : 'تعديل المهمة'),
      saveLabel: context.t(_t == null ? 'إضافة' : 'حفظ'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      children: [
        MallyTextField(label: context.t('العنوان'), controller: _title, maxLength: 200, hint: context.t('مثال: اتصل بالمحاسب بخصوص الإقرار'), error: _err('title'), onChanged: (_) => _touch()),
        FormSection(child: MallyTextField(label: context.t('الوصف'), controller: _description, maxLines: 3, maxLength: 2000, error: _err('description'), onChanged: (_) => _touch())),
        FormSection(child: PickDate(label: context.t('التاريخ'), value: _date, error: _err('date'), onChanged: (d) => setState(() => _date = d))),
        FormSection(
          child: ChoiceGroup(label: context.t('الوقت (اختياري)'), error: _err('time'), children: [
            ChoicePill(label: context.t('بدون'), selected: _time == null, onTap: () => setState(() => _time = null)),
            ChoicePill(
              label: _time ?? context.t('اختر الوقت'),
              icon: LucideIcons.clock,
              selected: _time != null,
              onTap: () async {
                final parts = _time?.split(':');
                final picked = await showTimePicker(context: context, initialTime: parts == null ? TimeOfDay.now() : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])));
                if (picked != null) setState(() => _time = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
              },
            ),
          ]),
        ),
        FormSection(child: OptionalDateChoice(label: context.t('الموعد النهائي (اختياري)'), value: _deadline, firstDate: _date, error: _err('deadline'), onChanged: (d) => setState(() => _deadline = d))),
        FormSection(
          child: ChoiceGroup(label: context.t('النوع'), children: [
            for (final c in taskCategories) ChoicePill(label: context.t(taskCategoryLabels[c]!), selected: _category == c, onTap: () => setState(() => _category = c)),
          ]),
        ),
        FormSection(
          child: ChoiceGroup(label: context.t('الأولوية'), children: [
            for (final (v, c) in [('low', p.textFaint), ('medium', p.warning), ('high', p.expense)]) ChoicePill(label: context.t(taskPriorityLabels[v]!), dot: c, selected: _priority == v, onTap: () => setState(() => _priority = v)),
          ]),
        ),
        FormSection(
          child: ChoiceGroup(label: context.t('التكرار'), children: [
            for (final r in const ['none', 'daily', 'weekly', 'monthly']) ChoicePill(label: context.t(taskRecurrenceLabels[r]!), selected: _recurrence == r, onTap: () => setState(() => _recurrence = r)),
          ]),
        ),
        if (_recurrence != 'none') ...[
          FormSection(top: 10, child: OptionalDateChoice(label: context.t('حتى تاريخ (اختياري)'), value: _until, firstDate: _date, error: _err('recurrenceUntil'), onChanged: (d) => setState(() => _until = d))),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('إكمال الموعد أو إلغاؤه يضيف الموعد التالي تلقائياً'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        ],
        FormSection(
          child: ChoiceGroup(label: context.t('مرتبطة بـ (اختياري)'), error: _err('link'), children: [
            ChoicePill(label: context.t('بدون ربط'), selected: _linkType == null, onTap: () => setState(() {
                  _linkType = null;
                  _linkId = null;
                })),
            for (final l in taskLinkTypes)
              ChoicePill(
                label: context.t(taskLinkLabels[l]!),
                selected: _linkType == l,
                onTap: () {
                  setState(() {
                    _linkType = l;
                    _linkId = null;
                  });
                  _loadOptions(l);
                },
              ),
          ]),
        ),
        if (_linkType != null)
          FormSection(
            top: 10,
            child: _loadingOptions
                ? Text(context.t('جارٍ التحميل…'), style: TextStyle(color: p.textMuted))
                : (_options ?? const []).isEmpty
                    ? Text(context.t('لا توجد سجلات'), style: TextStyle(color: p.textMuted))
                    : ChoiceGroup(label: context.t(taskLinkLabels[_linkType]!), children: [
                        for (final (id, name) in _options!) ChoicePill(label: name, selected: _linkId == id, onTap: () => setState(() => _linkId = id)),
                      ]),
          ),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(icon: LucideIcons.bellRing, title: context.t('تذكير'), subtitle: context.t('إشعار قبلها بيوم وفي يومها، ومرة إذا تأخرت.'), value: _remind, onChanged: (v) => setState(() => _remind = v)),
          ),
        ),
      ],
    );
  }
}
