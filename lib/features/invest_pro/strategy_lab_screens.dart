import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart' show WriteFailure;
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice;
import '../planning/common.dart';
import '../wealth/kit.dart';

// The Strategy Lab's data and rules (web features/strategy-lab: data.tsx,
// builder.tsx): price sources, historical price files (a preview that writes
// nothing, then a confirm with your decision for each symbol), the import
// history (undo), the imported stocks, and the strategies' rules. The prices
// are for the lab only: never in your portfolios' values.

const sourceKinds = {'exchange': 'البورصة', 'broker': 'شركة وساطة', 'data_vendor': 'مزود بيانات', 'publication': 'نشرة أو مطبوعة', 'other': 'أخرى'};
const _adjustments = {'as_traded': 'كما تداولت (غير معدلة)', 'source_adjusted': 'معدلة من المصدر للتجزئة والأسهم المجانية'};
const _modes = {'add_missing': 'إضافة التواريخ الناقصة فقط', 'correction': 'تصحيح: القيم الجديدة تحل محل القديمة لتواريخها'};
const _dateFormats = {'auto': 'تلقائي', 'iso': 'YYYY-MM-DD', 'ymd_slash': 'YYYY/MM/DD', 'dmy': 'يوم/شهر/سنة', 'mdy': 'شهر/يوم/سنة'};

/// The conditions (shared conditionLabel), in the web's order.
const conditionLabels = {
  'rsi_below': 'مؤشر القوة النسبية RSI أقل من',
  'rsi_above': 'مؤشر القوة النسبية RSI أعلى من',
  'macd_cross_above': 'خط MACD يعبر فوق خط الإشارة',
  'macd_cross_below': 'خط MACD يعبر تحت خط الإشارة',
  'macd_above_signal': 'خط MACD فوق خط الإشارة',
  'macd_below_signal': 'خط MACD تحت خط الإشارة',
  'price_above_sma': 'الإغلاق فوق المتوسط البسيط',
  'price_below_sma': 'الإغلاق تحت المتوسط البسيط',
  'price_cross_above_sma': 'الإغلاق يعبر فوق المتوسط البسيط',
  'price_cross_below_sma': 'الإغلاق يعبر تحت المتوسط البسيط',
  'price_above_ema': 'الإغلاق فوق المتوسط الأسي',
  'price_below_ema': 'الإغلاق تحت المتوسط الأسي',
  'sma_cross_above': 'المتوسط القصير يعبر فوق الطويل',
  'sma_cross_below': 'المتوسط القصير يعبر تحت الطويل',
  'close_breakout_high': 'الإغلاق أعلى من أعلى إغلاق في الأيام السابقة',
  'close_breakdown_low': 'الإغلاق أقل من أدنى إغلاق في الأيام السابقة',
};
const _paramLabels = {'period': 'الفترة (أيام)', 'value': 'القيمة', 'fast': 'القصير', 'slow': 'الطويل', 'signal': 'الإشارة', 'lookback': 'عدد الأيام السابقة'};

/// A new condition of a kind with the app's usual settings (shared INDICATOR_SETTINGS: RSI 14 · 30/70, MACD 12/26/9, SMA 20/50).
Map<String, Object> defaultCondition(String kind) => switch (kind) {
      'rsi_below' => {'kind': kind, 'period': 14, 'value': 30},
      'rsi_above' => {'kind': kind, 'period': 14, 'value': 70},
      'macd_cross_above' || 'macd_cross_below' || 'macd_above_signal' || 'macd_below_signal' => {'kind': kind, 'fast': 12, 'slow': 26, 'signal': 9},
      'sma_cross_above' || 'sma_cross_below' => {'kind': kind, 'fast': 20, 'slow': 50},
      'close_breakout_high' || 'close_breakdown_low' => {'kind': kind, 'lookback': 20},
      _ => {'kind': kind, 'period': 20},
    };

/// «مؤشر القوة النسبية RSI أقل من 30 (فترة 14)».
String conditionSummary(BuildContext context, Json c) {
  final label = context.t(conditionLabels[c.text('kind')] ?? c.text('kind'));
  if (c.containsKey('value')) return '$label ${c['value']} (${context.t('فترة {0}', [c['period'] ?? ''])})';
  if (c.containsKey('signal')) return '$label (${c['fast']}/${c['slow']}/${c['signal']})';
  if (c.containsKey('fast')) return '$label (${c['fast']}/${c['slow']})';
  if (c.containsKey('lookback')) return '$label (${context.t('{0} يوم', [c['lookback']])})';
  return '$label (${context.t('فترة {0}', [c['period'] ?? ''])})';
}

// ---------------------------------------------------------------- sources

class LabSourcesScreen extends StatelessWidget {
  const LabSourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('مصادر الأسعار'),
      actions: [IconButton(tooltip: context.t('إضافة'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const LabSourceFormScreen()))],
      body: ServerView<List<Json>>(
        load: repo.labSources,
        builder: (context, list, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          Text(context.t('من أين جاءت الأسعار التي تستوردها. لكل مصدر سلسلته الخاصة، ولا تُخلط المصادر في تجربة واحدة.'), style: TextStyle(fontSize: 12.5, color: context.palette.textMuted)),
          const SizedBox(height: 10),
          if (list.isEmpty)
            EmptyCard(icon: LucideIcons.database, title: context.t('لا توجد مصادر بعد. أضف مصدرًا قبل أول استيراد.'), action: PrimaryButton(label: context.t('إضافة'), icon: LucideIcons.plus, onPressed: () => openForm(context, const LabSourceFormScreen())))
          else
            FigureCard(children: [
              for (final s in list)
                Row(children: [
                  Expanded(
                    child: FigureRow(
                      label: s.text('name') + (s['archivedAt'] != null ? ' (${context.t('مؤرشف')})' : ''),
                      hint: '${context.t(sourceKinds[s.text('kind')] ?? s.text('kind'))} · ${context.t('{0} استيراد · {1} تجربة', [s.intOr('imports'), s.intOr('experiments')])}',
                      value: const SizedBox.shrink(),
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'edit') return openForm(context, LabSourceFormScreen(source: s));
                      if (v == 'archive') {
                        await runAction(context, () => repo.saveLabSource(s.intOr('id'), {'name': s.text('name'), 'kind': s.text('kind'), 'url': s['url'], 'notes': s['notes'], 'archived': s['archivedAt'] == null}), 'تم');
                        return;
                      }
                      if (await confirmAction(context, title: context.t('حذف المصدر {0}', [s.text('name')]), message: s.text('name'), confirmLabel: context.t('حذف')) && context.mounted) {
                        await runAction(context, () => repo.deleteLabSource(s.intOr('id')), 'تم الحذف');
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                      PopupMenuItem(value: 'archive', child: Text(context.t(s['archivedAt'] != null ? 'إلغاء الأرشفة' : 'أرشفة'))),
                      if (s.intOr('imports') == 0 && s.intOr('experiments') == 0) PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
                    ],
                  ),
                ]),
            ]),
        ]),
      ),
    );
  }
}

class LabSourceFormScreen extends StatefulWidget {
  const LabSourceFormScreen({super.key, this.source});

  final Json? source;

  @override
  State<LabSourceFormScreen> createState() => _LabSourceFormScreenState();
}

class _LabSourceFormScreenState extends State<LabSourceFormScreen> with FormStateKit {
  late final _name = TextEditingController(text: widget.source?.text('name') ?? '');
  late final _url = TextEditingController(text: widget.source?.str('url') ?? '');
  late final _notes = TextEditingController(text: widget.source?.str('notes') ?? '');
  late String _kind = widget.source?.text('kind') ?? 'exchange';

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(widget.source == null ? 'مصدر أسعار جديد' : 'تعديل المصدر'),
        saveLabel: context.t(widget.source == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final url = _url.text.trim();
          if (invalid({
            if (_name.text.trim().isEmpty) 'name': 'الاسم مطلوب',
            if (url.isNotEmpty && !RegExp(r'^https://\S+$').hasMatch(url)) 'url': 'الرابط يبدأ بـ https://',
          })) {
            return;
          }
          final s = widget.source;
          submit(
            () => Repos.of(context).parity.invest.saveLabSource(s?.intOr('id'), {
              'name': _name.text.trim(),
              'kind': _kind,
              'url': url.isEmpty ? null : url,
              'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
              if (s != null) 'archived': s['archivedAt'] != null,
            }),
            s == null ? 'أُضيف المصدر' : 'تم الحفظ',
          );
        },
        children: [
          FormSection(child: MallyTextField(label: context.t('اسم المصدر'), controller: _name, maxLength: 120, hint: context.t('مثال: نشرة البورصة اليومية'), error: err('name'), onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('النوع'), error: err('kind'), children: [
              for (final k in sourceKinds.entries) ChoicePill(label: context.t(k.value), selected: _kind == k.key, onTap: () => setState(() => (_kind = k.key, dirty = true))),
            ]),
          ),
          FormSection(child: MallyTextField(label: context.t('الرابط (اختياري)'), controller: _url, ltr: true, hint: 'https://', error: err('url'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, maxLines: 2, error: err('notes'), onChanged: (_) => touch())),
        ],
      );
}

// ---------------------------------------------------------------- strategies

class StrategiesScreen extends StatelessWidget {
  const StrategiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('الاستراتيجيات'),
      actions: [IconButton(tooltip: context.t('استراتيجية جديدة'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const StrategyFormScreen()))],
      body: ServerView<List<Json>>(
        load: repo.labStrategies,
        builder: (context, list, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          if (list.isEmpty)
            EmptyCard(icon: LucideIcons.flaskConical, title: context.t('لا توجد استراتيجيات بعد.'), action: PrimaryButton(label: context.t('استراتيجية جديدة'), icon: LucideIcons.plus, onPressed: () => openForm(context, const StrategyFormScreen())))
          else
            for (final s in list) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(s.text('name'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
                    ToneBadge(label: context.t('مراجعة {0}', [s.intOr('revision', 1)]), tone: Tone.neutral),
                    if (s['archivedAt'] != null) ...[const SizedBox(width: 4), ToneBadge(label: context.t('مؤرشفة'), tone: Tone.neutral)],
                  ]),
                  if (s['description'] != null) Text(s.text('description'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const SizedBox(height: 4),
                  Text(context.t('دخول: {0}', [s.objOr('definition').list('entry').map((c) => conditionSummary(context, c)).join(context.t(' و '))]), style: TextStyle(fontSize: 12, color: p.text)),
                  Text(
                    context.t('خروج: {0}', [
                      [
                        ...s.objOr('definition').list('exit').map((c) => conditionSummary(context, c)),
                        if (s.objOr('definition')['stopLossPercent'] != null) context.t('وقف خسارة {0}%', [s.objOr('definition')['stopLossPercent']!]),
                        if (s.objOr('definition')['takeProfitPercent'] != null) context.t('جني ربح {0}%', [s.objOr('definition')['takeProfitPercent']!]),
                        if (s.objOr('definition')['maxHoldingDays'] != null) context.t('بعد {0} يوم تداول', [s.objOr('definition')['maxHoldingDays']!]),
                      ].join(context.t(' أو ')),
                    ]),
                    style: TextStyle(fontSize: 12, color: p.text),
                  ),
                  Text(context.t('{0} تجربة', [s.intOr('experiments')]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                  Wrap(spacing: 6, children: [
                    if (s['archivedAt'] == null) TextButton(onPressed: () => openForm(context, StrategyFormScreen(strategy: s)), child: Text(context.t('تعديل'))),
                    TextButton(onPressed: () => runAction(context, () => repo.archiveStrategy(s.intOr('id'), s['archivedAt'] == null), 'تم'), child: Text(context.t(s['archivedAt'] != null ? 'إلغاء الأرشفة' : 'أرشفة'))),
                    if (s.intOr('experiments') == 0)
                      TextButton(
                        onPressed: () async {
                          if (await confirmAction(context, title: context.t('حذف'), message: s.text('name'), confirmLabel: context.t('حذف')) && context.mounted) await runAction(context, () => repo.deleteStrategy(s.intOr('id')), 'تم الحذف');
                        },
                        child: Text(context.t('حذف')),
                      ),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
          FootNote(context.t('الإشارة تُقرأ على إغلاق اليوم، والتنفيذ في يوم التداول التالي. وقف الخسارة وجني الربح يُفحصان على الإغلاق.')),
        ]),
      ),
    );
  }
}

class StrategyFormScreen extends StatefulWidget {
  const StrategyFormScreen({super.key, this.strategy});

  final Json? strategy;

  @override
  State<StrategyFormScreen> createState() => _StrategyFormScreenState();
}

class _StrategyFormScreenState extends State<StrategyFormScreen> with FormStateKit {
  late final Json _def = widget.strategy?.objOr('definition') ?? const {};
  late final _name = TextEditingController(text: widget.strategy?.text('name') ?? '');
  late final _description = TextEditingController(text: widget.strategy?.str('description') ?? '');
  late final List<Map<String, Object>> _entry = [for (final c in _def.list('entry')) Map<String, Object>.from(c)];
  late final List<Map<String, Object>> _exit = [for (final c in _def.list('exit')) Map<String, Object>.from(c)];
  late final _stop = TextEditingController(text: _def['stopLossPercent']?.toString() ?? '');
  late final _take = TextEditingController(text: _def['takeProfitPercent']?.toString() ?? '');
  late final _hold = TextEditingController(text: _def['maxHoldingDays']?.toString() ?? '');

  @override
  void initState() {
    super.initState();
    if (_entry.isEmpty) _entry.add(defaultCondition('rsi_below'));
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _stop, _take, _hold]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The indicator settings are numbers in the API's contract (periods, RSI levels, percents) — not money.
  num? _number(String t) => t.trim().isEmpty ? null : num.tryParse(t.trim());

  Widget _conditions(String key, List<Map<String, Object>> list) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassSurface(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: list[i]['kind'] as String,
                      items: [for (final k in conditionLabels.entries) DropdownMenuItem(value: k.key, child: Text(context.t(k.value), overflow: TextOverflow.ellipsis))],
                      onChanged: (v) => setState(() => (list[i] = defaultCondition(v!), dirty = true)),
                    ),
                  ),
                  IconButton(tooltip: context.t('حذف الشرط'), icon: const Icon(LucideIcons.trash2, size: 18), onPressed: () => setState(() => (list.removeAt(i), dirty = true))),
                ]),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final param in list[i].keys.where((k) => k != 'kind'))
                    SizedBox(
                      width: 92,
                      child: TextFormField(
                        key: ValueKey('$key-$i-${list[i]['kind']}-$param'),
                        initialValue: '${list[i][param]}',
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: context.t(_paramLabels[param] ?? param), isDense: true),
                        onChanged: (v) {
                          final n = num.tryParse(v.trim());
                          if (n != null) list[i][param] = param == 'value' ? n : n.toInt();
                          dirty = true;
                        },
                      ),
                    ),
                ]),
                if (err('definition.$key.$i') != null) Text(err('definition.$key.$i')!, style: TextStyle(fontSize: 12, color: context.palette.expense)),
              ]),
            ),
          ),
        if (list.length < 5)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(onPressed: () => setState(() {
                  list.add(defaultCondition('rsi_below'));
                  dirty = true;
                }), icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('إضافة شرط'))),
          ),
        if (err('definition.$key') != null) Text(err('definition.$key')!, style: TextStyle(fontSize: 12, color: context.palette.expense)),
      ]);

  @override
  Widget build(BuildContext context) => FormPage(
        title: widget.strategy == null ? context.t('استراتيجية جديدة') : context.t('تعديل الاستراتيجية (مراجعة {0})', [widget.strategy!.intOr('revision', 1)]),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final stop = _number(_stop.text);
          final take = _number(_take.text);
          final hold = _number(_hold.text);
          if (invalid({
            if (_name.text.trim().isEmpty) 'name': 'الاسم مطلوب',
            if (_entry.isEmpty) 'definition.entry': 'أضف شرط دخول واحدًا على الأقل',
            if (_stop.text.trim().isNotEmpty && stop == null) 'definition.stopLossPercent': 'أدخل رقمًا',
            if (_take.text.trim().isNotEmpty && take == null) 'definition.takeProfitPercent': 'أدخل رقمًا',
            if (_hold.text.trim().isNotEmpty && (hold == null || hold != hold.toInt())) 'definition.maxHoldingDays': 'أدخل رقمًا صحيحًا',
            if (_exit.isEmpty && stop == null && take == null && hold == null) 'definition.exit': 'حدد طريقة خروج: شرط خروج أو وقف خسارة أو جني ربح أو مدة احتفاظ',
          })) {
            return;
          }
          submit(
            () => Repos.of(context).parity.invest.saveStrategy(widget.strategy?.intOr('id'), {
              'name': _name.text.trim(),
              'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
              'definition': {'version': 1, 'entry': _entry, 'exit': _exit, 'stopLossPercent': stop, 'takeProfitPercent': take, 'maxHoldingDays': hold?.toInt()},
            }),
            'حُفظت الاستراتيجية',
          );
        },
        children: [
          FormSection(child: MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 80, error: err('name'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('وصف (اختياري)'), controller: _description, maxLength: 500, onChanged: (_) => touch())),
          FormSection(child: Text(context.t('شروط الدخول (كلها معًا على إغلاق اليوم)'), style: const TextStyle(fontWeight: FontWeight.w800))),
          FormSection(child: _conditions('entry', _entry)),
          FormSection(child: Text(context.t('شروط الخروج (أي واحد منها)'), style: const TextStyle(fontWeight: FontWeight.w800))),
          FormSection(child: _conditions('exit', _exit)),
          FormSection(child: MallyTextField(label: context.t('وقف الخسارة % (اختياري)'), controller: _stop, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('definition.stopLossPercent'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('جني الربح % (اختياري)'), controller: _take, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('definition.takeProfitPercent'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('أقصى مدة احتفاظ (أيام تداول)'), controller: _hold, ltr: true, keyboardType: TextInputType.number, error: err('definition.maxHoldingDays'), onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('الإشارة تُقرأ على إغلاق اليوم، والتنفيذ في يوم التداول التالي. وقف الخسارة وجني الربح يُفحصان على الإغلاق.'))),
          FormSection(child: Text(context.t('لا يُقرّب أي مؤشر من بيانات ناقصة.'), style: TextStyle(fontSize: 12, color: context.palette.textMuted))),
        ],
      );
}

// ---------------------------------------------------------------- price import

class PriceImportScreen extends StatefulWidget {
  const PriceImportScreen({super.key});

  @override
  State<PriceImportScreen> createState() => _PriceImportScreenState();
}

class _PriceImportScreenState extends State<PriceImportScreen> {
  List<Json>? _sources;
  List<Json> _instruments = const [];
  PickedFile? _file;
  int? _source;
  String? _adjustment;
  String _dateFormat = 'auto';
  final _symbol = TextEditingController();
  bool _priceIsClose = false;
  Json? _preview;
  String _mode = 'add_missing';
  final Map<String, Map<String, Object?>> _decisions = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repo = Repos.of(context).parity.invest;
      try {
        final s = await repo.labSources();
        final i = await repo.labInstruments();
        if (mounted) setState(() => (_sources = [for (final x in s) if (x['archivedAt'] == null) x], _instruments = i));
      } on WriteFailure catch (e) {
        if (mounted) setState(() => (_sources = const [], _error = e.message));
      }
    });
  }

  @override
  void dispose() {
    _symbol.dispose();
    super.dispose();
  }

  Map<String, Object?> get _options => {
        'fileName': _file?.name,
        'sourceId': _source,
        'adjustment': _adjustment,
        'dateFormat': _dateFormat,
        if (_symbol.text.trim().isNotEmpty) 'symbol': _symbol.text.trim().toUpperCase(),
        'priceIsClose': _priceIsClose,
      };

  void _changed() => setState(() {
        _preview = null;
        _decisions.clear();
        _error = null;
      });

  Future<void> _run(Future<void> Function() call) async {
    setState(() => (_busy = true, _error = null));
    try {
      await call();
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on FileActionFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _name(int? id) {
    final i = _instruments.where((x) => x.intOrNull('id') == id).firstOrNull;
    return i == null ? '#$id' : '${i.text('symbol')} — ${i.text('name')}';
  }

  String _identity(Json c) => switch (c.text('kind')) {
        'isin_match' => context.t('مطابق برقم ISIN لـ {0}', [_name(c.intOrNull('instrumentId'))]),
        'confirm' => context.t('سهم واحد مسجل يغطي كل التواريخ: {0}. أكد أن هذه الصفوف له.', [_name(c.intOrNull('instrumentId'))]),
        'reference' => context.t('في قائمة البورصة الحالية باسم {0}. الرمز قد يكون لشركة أخرى قبل ذلك؛ احذف الصفوف التي لا تتأكد منها.', [c.text('name')]),
        'declare' => context.t('غير معروف: عرّف سهمًا تاريخيًا (الاسم مطلوب) أو تخطَّه.'),
        'ambiguous' => context.t('ملتبس: أكثر من سهم أو تواريخ خارج فترات الإدراج المعروفة. اختر السهم أو تخطَّ الرمز.'),
        _ => c.text('reason') == 'isin_other_symbol'
            ? context.t('تعارض: رقم ISIN مسجل لسهم برمز آخر. لا يُستورد.')
            : c.text('reason') == 'several_isins'
                ? context.t('تعارض: الملف يذكر أكثر من رقم ISIN لنفس الرمز. لا يُستورد.')
                : context.t('تعارض: رقم ISIN يختلف عن السهم المسجل لهذا الرمز والفترة. لا يُستورد.'),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repo = Repos.of(context).parity.invest;
    final ready = _file != null && _source != null && _adjustment != null;
    final pv = _preview;
    final instruments = pv?.list('instruments') ?? const <Json>[];
    final undecided = [for (final i in instruments) if (!_decisions.containsKey(i.text('symbol'))) i.text('symbol')];
    return PlanningScaffold(
      title: context.t('استيراد أسعار تاريخية (CSV)'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Text(context.t('أعمدة مطلوبة: الرمز والتاريخ والإغلاق؛ اختيارية: الافتتاح والأعلى والأدنى والحجم وISIN والاسم. عمود "الإغلاق المعدل" لا يُقرأ. لا يُكتب شيء قبل التأكيد، ولا يُستبدل أي سعر تلقائيًا.'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
        const SizedBox(height: 12),
        if (_sources == null)
          const Center(child: CircularProgressIndicator())
        else if (_sources!.isEmpty)
          InfoCard(text: context.t('أضف مصدر أسعار أولًا.'), icon: LucideIcons.info, tone: p.warning)
        else ...[
          NavRow(
            icon: LucideIcons.fileUp,
            label: _file == null ? context.t('ملف CSV') : _file!.name,
            hint: _file == null ? context.t('اختيار ملف') : context.t('{0} ك.ب', [(_file!.bytes.length / 1024).ceil()]),
            onTap: _busy
                ? null
                : () => _run(() async {
                      final f = await FileActions.instance.pick(types: const ['text/csv', 'text/comma-separated-values', 'text/plain', 'application/octet-stream']);
                      if (f != null && mounted) {
                        setState(() {
                          _file = f;
                          _preview = null;
                          _decisions.clear();
                        });
                      }
                    }),
          ),
          const SizedBox(height: 8),
          ChoiceGroup(label: context.t('المصدر'), children: [for (final s in _sources!) ChoicePill(label: s.text('name'), selected: _source == s.intOrNull('id'), onTap: () {
                _source = s.intOrNull('id');
                _changed();
              })]),
          const SizedBox(height: 8),
          ChoiceGroup(label: context.t('أساس الأسعار في الملف'), children: [for (final a in _adjustments.entries) ChoicePill(label: context.t(a.value), selected: _adjustment == a.key, onTap: () {
                _adjustment = a.key;
                _changed();
              })]),
          Text(context.t('مطلوب: لا يوجد خيار "لا أعرف".'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          const SizedBox(height: 8),
          ChoiceGroup(label: context.t('صيغة التاريخ'), children: [for (final f in _dateFormats.entries) ChoicePill(label: context.t(f.value), selected: _dateFormat == f.key, onTap: () {
                _dateFormat = f.key;
                _changed();
              })]),
          const SizedBox(height: 8),
          MallyTextField(label: context.t('سهم واحد للملف كله (اختياري)'), controller: _symbol, ltr: true, maxLength: 20, hint: context.t('إن لم يكن في الملف عمود للرمز'), onChanged: (_) => _changed()),
          ToggleRow(title: context.t('عمود "price" هو سعر الإغلاق'), value: _priceIsClose, onChanged: (v) {
                _priceIsClose = v;
                _changed();
              }),
          const SizedBox(height: 8),
          PrimaryButton(
            label: context.t('معاينة (لا يُحفظ شيء)'),
            icon: LucideIcons.eye,
            phase: _busy && pv == null ? ButtonPhase.loading : ButtonPhase.idle,
            onPressed: !ready || _busy
                ? null
                : () => _run(() async {
                      setState(() {
                        _preview = null;
                        _decisions.clear();
                      });
                      final r = await repo.previewPrices(_file!.bytes, _options);
                      if (mounted) setState(() => _preview = r);
                    }),
          ),
        ],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: InfoCard(text: context.t(_error!), icon: LucideIcons.circleAlert, tone: p.expense)),
        if (pv != null && pv['ok'] == false) Padding(padding: const EdgeInsets.only(top: 10), child: InfoCard(text: context.t('لا يمكن قراءة الملف: {0}', [pv.objOr('error').text('code', pv.text('error'))]), icon: LucideIcons.circleAlert, tone: p.expense)),
        if (pv != null && pv['ok'] == true) ...[
          PageHeading(context.t('المعاينة')),
          if (pv['sameFile'] is Json) InfoCard(text: context.t('هذا الملف استُورد من نفس المصدر في {0}؛ كل صفوفه موجودة. تراجع عن ذلك الاستيراد أولًا إن أردت تحميله من جديد.', [pv.objOr('sameFile').text('createdAt').split('T').first]), icon: LucideIcons.copy, tone: p.warning),
          StatGrid(children: [
            StatTile(label: context.t('الصفوف'), child: Text('${pv.intOr('totalRows')}')),
            StatTile(label: context.t('مقبولة'), child: Text('${pv.intOr('accepted')}')),
            StatTile(label: context.t('مرفوضة'), child: Text('${pv.intOr('rejectedTotal')}')),
            StatTile(label: context.t('مكررة مطابقة'), child: Text('${pv.intOr('duplicates')}')),
          ]),
          const SizedBox(height: 6),
          Text(
            context.t('صيغة التاريخ: {0} · الفاصل: {1} · أعمدة مقروءة: {2}', [context.t(_dateFormats[pv.text('dateFormat')] ?? pv.text('dateFormat')), pv.text('separator'), pv.objOr('columns').objOr('mapped').keys.join(', ')]),
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
          if (pv.flag('modeRequired')) ...[
            const SizedBox(height: 8),
            ChoiceGroup(label: context.t('توجد أسعار مختلفة عن المسجلة من نفس المصدر. اختر:'), children: [for (final m in _modes.entries) ChoicePill(label: context.t(m.value), selected: _mode == m.key, onTap: () => setState(() => _mode = m.key))]),
            Text(context.t('في الحالتين لا يُحذف أي سعر: القديم يبقى محفوظًا، والتواريخ الغائبة عن الملف الجديد تبقى كما هي.'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          ],
          if (pv.list('rejected').isNotEmpty) ...[
            PageHeading(context.t('الصفوف المرفوضة ({0})', [pv.intOr('rejectedTotal')])),
            FigureCard(children: [
              for (final r in pv.list('rejected').take(30)) FigureRow(label: '${context.t('السطر')} ${r.text('line')} · ${r.text('symbol', '—')} · ${r.text('date', '—')}', value: Text(r.text('error', r.text('reason')), style: const TextStyle(fontSize: 12))),
            ]),
          ],
          for (final i in instruments) _instrumentCard(i),
          const SizedBox(height: 12),
          if (undecided.isNotEmpty) Text(context.t('حدد ما يتم مع: {0}', [undecided.join(context.t('، '))]), style: TextStyle(fontSize: 12, color: p.warning)),
          PrimaryButton(
            label: context.t('تأكيد الاستيراد'),
            icon: LucideIcons.check,
            phase: _busy ? ButtonPhase.loading : ButtonPhase.idle,
            onPressed: !pv.flag('canConfirm') || undecided.isNotEmpty || _busy
                ? null
                : () => _run(() async {
                      final repos = Repos.of(context);
                      final nav = Navigator.of(context);
                      final done = context.t('استُورد {0} سعرًا ({1} موجود بالفعل أو متخطى، {2} مرفوض)');
                      final r = await repo.confirmPrices({
                        ..._options,
                        'content': base64Encode(_file!.bytes),
                        'mode': _mode,
                        'decisions': [for (final e in _decisions.entries) {'symbol': e.key, ...e.value}],
                      });
                      repos.changed();
                      if (!mounted) return;
                      nav.pop(done.replaceAll('{0}', '${r.intOr('bars')}').replaceAll('{1}', '${r.intOr('skipped')}').replaceAll('{2}', '${r.intOr('rejected')}'));
                    }),
          ),
        ],
      ]),
    );
  }

  Widget _instrumentCard(Json i) {
    final p = context.palette;
    final symbol = i.text('symbol');
    final c = i.objOr('coverage');
    final id = i.objOr('identity');
    final kind = id.text('kind');
    final d = _decisions[symbol];
    final options = <(String, Map<String, Object?>)>[
      if (kind == 'isin_match' || kind == 'confirm') (context.t('نعم، هذه الصفوف لـ {0}', [_name(id.intOrNull('instrumentId'))]), {'action': 'existing', 'instrumentId': id.intOrNull('instrumentId')}),
      if (kind == 'ambiguous')
        for (final cid in [for (final x in (id['candidateIds'] as List? ?? const [])) (x as num).toInt()]) (_name(cid), {'action': 'existing', 'instrumentId': cid}),
      if (kind == 'reference') (context.t('إنشاء السهم من القائمة الحالية'), {'action': 'create_reference'}),
      if (kind == 'declare' || kind == 'reference' || kind == 'ambiguous') (context.t('تعريف سهم تاريخي'), {'action': 'declare', 'name': id.str('name') ?? '', 'isin': id['isin'], 'listedOn': null, 'delistedOn': null}),
      (context.t('تخطي هذا الرمز'), {'action': 'skip'}),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GlassSurface(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(symbol, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
          Text(context.t('{0} صف · {1} – {2}', [i.intOr('rows'), c.text('firstDate', '—'), c.text('lastDate', '—')]), style: TextStyle(fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 4),
          Text(_identity(id), style: TextStyle(fontSize: 12.5, color: kind == 'conflict' ? p.expense : p.text)),
          if (i.flag('basisConflict')) Text(context.t('أسعار هذا السهم من نفس المصدر مسجلة بأساس تسعير آخر؛ لا يُخلط الأساسان. سجّل الملف كمصدر منفصل أو تخطَّ الرمز.'), style: TextStyle(fontSize: 12, color: p.expense)),
          if (i.intOr('outsidePeriod') > 0) Text(context.t('{0} صف خارج فترة إدراج السهم سيُرفض', [i.intOr('outsidePeriod')]), style: TextStyle(fontSize: 12, color: p.warning)),
          Text(context.t('أيام تداول بلا سعر بين أول وآخر تاريخ: {0} · أطول فجوة: {1}', [c.intOr('missingTradingDays'), c.intOr('longestGap')]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          if (i['diff'] is Json)
            Text(
              context.t('مقارنة بنفس المصدر: {0} تاريخ جديد، {1} مختلف، {2} مطابق، {3} موجود سابقًا وغائب عن الملف (لن يُحذف)', [
                (i.objOr('diff')['added'] as List? ?? const []).length,
                i.objOr('diff').intOr('changedTotal'),
                i.objOr('diff').intOr('identical'),
                (i.objOr('diff')['missingFromFile'] as List? ?? const []).length,
              ]),
              style: TextStyle(fontSize: 11.5, color: p.textFaint),
            ),
          const SizedBox(height: 6),
          ChoiceGroup(label: context.t('الإجراء'), children: [
            for (final (label, value) in options)
              ChoicePill(
                label: label,
                selected: d != null && d['action'] == value['action'] && d['instrumentId'] == value['instrumentId'],
                onTap: () => setState(() => _decisions[symbol] = Map.of(value)),
              ),
          ]),
          if (d?['action'] == 'declare') ...[
            const SizedBox(height: 6),
            TextFormField(initialValue: '${d!['name'] ?? ''}', decoration: InputDecoration(labelText: context.t('اسم الشركة')), onChanged: (v) => d['name'] = v.trim()),
            TextFormField(initialValue: '${d['isin'] ?? ''}', textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'ISIN'), onChanged: (v) => d['isin'] = v.trim().isEmpty ? null : v.trim().toUpperCase()),
            OptionalDateChoice(label: context.t('تاريخ الإدراج'), value: d['listedOn'] == null ? null : parseDay('${d['listedOn']}'), onChanged: (x) => setState(() => d['listedOn'] = x == null ? null : isoDay(x))),
            OptionalDateChoice(label: context.t('تاريخ الشطب (إن وُجد)'), value: d['delistedOn'] == null ? null : parseDay('${d['delistedOn']}'), onChanged: (x) => setState(() => d['delistedOn'] = x == null ? null : isoDay(x))),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- history and stocks

class LabImportsScreen extends StatelessWidget {
  const LabImportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('سجل استيراد الأسعار'),
      body: ServerView<List<Json>>(
        load: repo.labImports,
        builder: (context, list, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          if (list.isEmpty)
            EmptyCard(icon: LucideIcons.database, title: context.t('لا توجد استيرادات بعد'))
          else
            for (final b in list) ...[
              GlassSurface(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(b.text('fileName'), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                    ToneBadge(
                      label: context.t(b.text('status') == 'undone' ? 'تم التراجع' : (b.text('status') == 'partial' ? 'جزئي' : 'مكتمل')),
                      tone: b.text('status') == 'undone' ? Tone.neutral : (b.text('status') == 'partial' ? Tone.warn : Tone.good),
                    ),
                  ]),
                  Text('${context.t('مستورد: {0}، {1}', [b.text('sourceName'), b.text('createdAt').split('T').first])} · ${context.t(_adjustments[b.text('adjustment')] ?? '')} · ${context.t(_modes[b.text('mode')] ?? '')}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                  Text(context.t('{0} سعر · {1} – {2} · {3}', [b.intOr('bars'), b.text('firstDate'), b.text('lastDate'), b.list('instruments').map((i) => i.text('symbol')).join(', ')]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  if (b.list('usedBy').isNotEmpty) Text(context.t('تستخدمه {0} تجربة محفوظة؛ لا يمكن التراجع عنه قبل حذفها.', [b.list('usedBy').length]), style: TextStyle(fontSize: 12, color: p.warning)),
                  if (b.text('status') != 'undone')
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: b.list('usedBy').isNotEmpty
                            ? null
                            : () async {
                                if (await confirmAction(context, title: context.t('تراجع'), message: b.text('fileName'), confirmLabel: context.t('تراجع')) && context.mounted) {
                                  await runAction(context, () => repo.undoLabImport(b.intOr('importBatchId')), 'تم التراجع عن الاستيراد');
                                }
                              },
                        icon: const Icon(LucideIcons.undo2, size: 16),
                        label: Text(context.t('تراجع')),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
            ],
        ]),
      ),
    );
  }
}

class LabInstrumentsScreen extends StatelessWidget {
  const LabInstrumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('الأسهم والأسعار المستوردة'),
      body: ServerView<List<Json>>(
        load: repo.labInstruments,
        builder: (context, list, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          Text(context.t('هذه الأسعار للمختبر فقط: لا تدخل في قيمة محافظك ولا أرباحها ولا الرسوم البيانية ولا الماسح.'), style: TextStyle(fontSize: 12.5, color: context.palette.textMuted)),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Text(context.t('لا توجد أسهم بعد؛ تُنشأ عند تأكيد استيراد.'), style: TextStyle(color: context.palette.textMuted))
          else
            FigureCard(children: [
              for (final i in list)
                Row(children: [
                  Expanded(
                    child: FigureRow(
                      label: '${i.text('symbol')} — ${i.text('name')}',
                      hint: [for (final s in i.list('series')) context.t('{0}: {1} يوم، {2} – {3}، {4}', [s.text('sourceName'), s.intOr('bars'), s.text('firstDate'), s.text('lastDate'), context.t(_adjustments[s.text('adjustment')] ?? '')])].join('\n'),
                      value: const SizedBox.shrink(),
                    ),
                  ),
                  if (i.list('series').isEmpty)
                    IconButton(
                      tooltip: context.t('حذف {0}', [i.text('symbol')]),
                      icon: const Icon(LucideIcons.trash2, size: 18),
                      onPressed: () => runAction(context, () => repo.deleteLabInstrument(i.intOr('id')), 'تم الحذف'),
                    ),
                ]),
            ]),
        ]),
      ),
    );
  }
}
