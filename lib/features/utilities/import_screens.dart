import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';

// ---------------------------------------------------------------- data

/// Imports (web ImportWizard): the server reads the file (CSV / Excel), the
/// app maps its columns to the dataset's fields, the server checks every row
/// (preview) and imports only on confirmation — all or only the valid rows.
/// An import can be undone from the history.
class ImportsRepository extends ServerRepo {
  const ImportsRepository(super.api);

  Future<Json> analyze(String fileName, List<int> bytes) async => (await upload('/imports/analyze', bytes, query: {'fileName': fileName})) as Json;

  Future<Json> preview(Json body) async => (await post('/imports/preview', body)) as Json;

  Future<Json> commit(Json body) async => (await post('/imports', body)) as Json;

  Future<List<Json>> history() => fetchList('/imports');

  Future<void> undo(int id) => post('/imports/$id/undo');
}

class ImportField {
  const ImportField({required this.key, required this.label, required this.kind, required this.required, required this.synonyms, required this.weak, required this.hint});
  final String key;
  final String label;
  final String kind;
  final bool required;
  final List<String> synonyms;
  final List<String> weak;
  final String hint;
}

class ImportDataset {
  const ImportDataset({required this.key, required this.label, required this.description, required this.fields});
  final String key;
  final String label;
  final String description;
  final List<ImportField> fields;
}

/// The datasets and their fields, generated from packages/shared/import-export/datasets.ts.
Future<List<ImportDataset>> loadImportDatasets() async => parseImportDatasets(await rootBundle.loadString('assets/import_datasets.json'));

List<ImportDataset> parseImportDatasets(String source) {
  final j = jsonDecode(source) as Json;
  return [
    for (final d in j.list('datasets'))
      ImportDataset(
        key: d.text('key'),
        label: d.text('label'),
        description: d.text('description'),
        fields: [
          for (final f in d.list('fields'))
            ImportField(key: f.text('key'), label: f.text('label'), kind: f.text('kind'), required: f.flag('required'), synonyms: f.strings('synonyms'), weak: f.strings('weak'), hint: f.text('hint')),
        ],
      ),
  ];
}

// The column matching of packages/shared/import-export/parse.ts (suggestMapping) — only a
// first guess the user can change; every value is checked by the server's preview.

String _asciiDigits(String s) => s
    .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}')
    .replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
    .replaceAll('٫', '.')
    .replaceAll('٬', ',');

String _normalizeName(String s) => s
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْـ]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');

String normalizeImportHeader(String s) {
  final spaced = _asciiDigits(s).replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}').replaceAll(RegExp(r'[(\[{].*?[)\]}]'), ' ').replaceAll(RegExp(r'[*:_\-./\\%#|]+'), ' ');
  return _normalizeName(spaced).split(' ').where((w) => w.isNotEmpty).map((w) => w.length > 3 && w.startsWith('ال') ? w.substring(2) : w).join(' ');
}

String _compact(String s) => s.replaceAll(RegExp(r'\s+'), '');

int _score(String header, ImportField f) {
  final h = _compact(normalizeImportHeader(header));
  if (h.isEmpty) return 0;
  final strong = f.synonyms.map((s) => _compact(normalizeImportHeader(s))).toList();
  final weak = f.weak.map((s) => _compact(normalizeImportHeader(s))).toList();
  if (h == _compact(normalizeImportHeader(f.label))) return 10;
  if (strong.contains(h)) return 8;
  if (weak.contains(h)) return 4;
  if (strong.any((s) => s.length >= 4 && (h.contains(s) || (h.length >= 4 && s.contains(h))))) return 2;
  if (weak.any((s) => s.length >= 4 && h.contains(s))) return 1;
  return 0;
}

Map<String, int?> suggestImportMapping(ImportDataset d, List<String> headers) {
  final candidates = <({String field, int col, double score})>[];
  for (var fi = 0; fi < d.fields.length; fi++) {
    for (var col = 0; col < headers.length; col++) {
      final s = _score(headers[col], d.fields[fi]);
      if (s > 0) candidates.add((field: d.fields[fi].key, col: col, score: s * 1000 - fi * 10 - col / 100));
    }
  }
  candidates.sort((a, b) => b.score.compareTo(a.score));
  final mapping = <String, int?>{for (final f in d.fields) f.key: null};
  final used = <int>{};
  for (final c in candidates) {
    if (mapping[c.field] != null || used.contains(c.col)) continue;
    mapping[c.field] = c.col;
    used.add(c.col);
  }
  return mapping;
}

// ---------------------------------------------------------------- screens

const _duplicateLabels = {'skip': 'تخطّي المكرر', 'import': 'استيراد المكرر أيضاً', 'review': 'مراجعة المكرر'};
const _modeLabels = {'atomic': 'الكل أو لا شيء', 'partial': 'الصفوف الصحيحة فقط'};
const _batchStatusLabels = {'completed': 'مكتمل', 'partial': 'جزئي', 'failed': 'فشل', 'undone': 'تم التراجع'};

/// «استيراد البيانات» (web ImportWizard): pick a CSV or Excel file → the
/// server reads it → choose what it holds and match its columns → the server
/// checks every row → import.
class ImportWizardScreen extends StatefulWidget {
  const ImportWizardScreen({super.key});

  @override
  State<ImportWizardScreen> createState() => _ImportWizardScreenState();
}

class _ImportWizardScreenState extends State<ImportWizardScreen> {
  List<ImportDataset>? _datasets;
  Json? _analysis;
  int _sheet = 0;
  ImportDataset? _dataset;
  Map<String, int?> _mapping = {};
  String _duplicates = 'skip';
  String _mode = 'atomic';
  bool _createMissing = false;
  Json? _preview;
  Json? _result;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    loadImportDatasets().then((d) {
      if (mounted) setState(() => _datasets = d);
    });
  }

  ImportsRepository get _repo => Repos.of(context).parity.imports;

  Json get _sheetJ => _analysis!.list('sheets')[_sheet];

  List<String> get _headers => _sheetJ.strings('headers');

  void _chooseDataset(ImportDataset d) => setState(() {
        _dataset = d;
        _mapping = suggestImportMapping(d, _headers);
        _preview = null;
      });

  Future<void> _run(Future<void> Function() call) async {
    setState(() => (_busy = true, _error = null));
    try {
      await call();
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.fields.values.firstOrNull ?? e.message);
    } on FileActionFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() => _run(() async {
        final f = await FileActions.instance.pick(types: const ['text/csv', 'text/comma-separated-values', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'application/vnd.ms-excel', 'application/octet-stream']);
        if (f == null) return;
        final a = await _repo.analyze(f.name, f.bytes);
        if (!mounted) return;
        setState(() {
          _analysis = a;
          _sheet = 0;
          _preview = null;
          _result = null;
          final suggested = _sheetJ.str('suggestedDataset');
          final d = _datasets?.where((x) => x.key == suggested).firstOrNull;
          _dataset = null;
          if (d != null) _chooseDataset(d);
        });
      });

  Json get _body => {
        'dataset': _dataset!.key,
        'mapping': _mapping,
        'rows': _sheetJ.list('rows'),
        'options': {'duplicates': _duplicates, 'createMissing': _createMissing, 'mode': _mode},
      };

  Future<void> _check() => _run(() async {
        final missing = _dataset!.fields.where((f) => f.required && _mapping[f.key] == null).map((f) => context.t(f.label)).toList();
        if (missing.isNotEmpty) throw WriteFailure(message: context.t('حدد أعمدة الحقول المطلوبة: {0}', [missing.join('، ')]));
        final p = await _repo.preview(_body);
        if (mounted) setState(() => _preview = p);
      });

  Future<void> _commit() => _run(() async {
        final file = _analysis!.objOr('file');
        final r = await _repo.commit({
          ..._body,
          'file': {'name': file.text('name'), 'type': file.text('type'), 'size': file.intOr('size'), 'hash': file.text('hash')},
          'sheetName': _sheetJ.str('name'),
          'forceRows': <int>[],
        });
        if (!mounted) return;
        Repos.of(context).changed();
        setState(() => _result = r);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = _analysis;
    return PlanningScaffold(
      title: context.t('استيراد البيانات'),
      actions: [IconButton(tooltip: context.t('سجل الاستيراد'), icon: const Icon(LucideIcons.history), onPressed: () => pushPage(context, const ImportHistoryScreen()))],
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        if (_error != null) ...[InfoCard(text: context.t(_error!), icon: LucideIcons.circleAlert, tone: p.expense), const SizedBox(height: 10)],
        if (_result != null)
          _ResultCard(r: _result!, onAnother: () => setState(() => (_analysis = null, _preview = null, _result = null, _dataset = null)))
        else if (a == null) ...[
          EmptyCard(
            icon: LucideIcons.fileSpreadsheet,
            title: context.t('استورد من ملف Excel أو CSV'),
            text: context.t('المعاملات، الدخل، المصروفات، التحويلات، الذهب، الشهادات، المحافظ، التصنيفات ومصادر الدخل. 4 ميجابايت و5,000 صف على الأكثر.'),
            action: PrimaryButton(label: context.t('اختيار ملف'), icon: LucideIcons.upload, phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _pick),
          ),
          FootNote(context.t('لا يُسجَّل شيء قبل أن تراجع النتيجة وتؤكد الاستيراد.')),
        ] else ...[
          GlassSurface(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(LucideIcons.fileSpreadsheet, color: p.brandText),
              const SizedBox(width: 10),
              Expanded(child: Text(a.objOr('file').text('name'), style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong))),
              TextButton(onPressed: _busy ? null : _pick, child: Text(context.t('تغيير'))),
            ]),
          ),
          if (a.list('previousImports').isNotEmpty) ...[const SizedBox(height: 8), InfoCard(text: context.t('استوردت هذا الملف من قبل ({0} مرة). المكرر يُكتشف ويُتخطى افتراضياً.', [a.list('previousImports').length]), icon: LucideIcons.copy, tone: p.warning)],
          if (a.list('sheets').length > 1) ...[
            PageHeading(context.t('الورقة')),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < a.list('sheets').length; i++)
                ChoicePill(label: a.list('sheets')[i].text('name'), selected: _sheet == i, onTap: () => setState(() => (_sheet = i, _dataset = null, _preview = null))),
            ]),
          ],
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('{0} صف · {1} عمود', [_sheetJ.list('rows').length, _headers.length]), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
          if (_sheetJ.flag('tooManyRows')) Text(context.t('الملف أكبر من الحد: يُستورد أول 5,000 صف فقط.'), style: TextStyle(fontSize: 12, color: p.warning)),
          PageHeading(context.t('ما الذي يحتويه الملف؟')),
          if (_datasets == null)
            const Center(child: CircularProgressIndicator())
          else
            Wrap(spacing: 6, runSpacing: 6, children: [for (final d in _datasets!) ChoicePill(label: context.t(d.label), selected: _dataset?.key == d.key, onTap: () => _chooseDataset(d))]),
          if (_dataset != null) ...[
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t(_dataset!.description), style: TextStyle(fontSize: 12, color: p.textFaint))),
            PageHeading(context.t('مطابقة الأعمدة')),
            GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final f in _dataset!.fields)
                  ListTile(
                    dense: true,
                    title: Text('${context.t(f.label)}${f.required ? ' *' : ''}', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                    subtitle: Text(context.t(f.hint), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                    trailing: DropdownButton<int?>(
                      value: _mapping[f.key],
                      hint: Text(context.t('لا يوجد'), style: TextStyle(color: f.required ? p.expense : p.textFaint)),
                      onChanged: (v) => setState(() => (_mapping[f.key] = v, _preview = null)),
                      items: [
                        DropdownMenuItem<int?>(value: null, child: Text(context.t('لا يوجد'))),
                        for (var i = 0; i < _headers.length; i++) DropdownMenuItem<int?>(value: i, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Text(_headers[i].isEmpty ? context.t('عمود {0}', [i + 1]) : _headers[i], overflow: TextOverflow.ellipsis))),
                      ],
                    ),
                  ),
              ]),
            ),
            PageHeading(context.t('الخيارات')),
            ChoiceGroup(label: context.t('الصفوف المكررة'), children: [
              for (final d in _duplicateLabels.entries) ChoicePill(label: context.t(d.value), selected: _duplicates == d.key, onTap: () => setState(() => (_duplicates = d.key, _preview = null))),
            ]),
            const SizedBox(height: 8),
            ChoiceGroup(label: context.t('عند وجود أخطاء'), children: [
              for (final m in _modeLabels.entries) ChoicePill(label: context.t(m.value), selected: _mode == m.key, onTap: () => setState(() => (_mode = m.key, _preview = null))),
            ]),
            const SizedBox(height: 8),
            GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(title: context.t('إنشاء التصنيفات ومصادر الدخل غير الموجودة'), value: _createMissing, onChanged: (v) => setState(() => (_createMissing = v, _preview = null))),
            ),
            const SizedBox(height: 14),
            if (_preview == null)
              PrimaryButton(label: context.t('فحص الملف'), icon: LucideIcons.scanSearch, phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _check)
            else ...[
              _PreviewCard(pv: _preview!),
              const SizedBox(height: 12),
              PrimaryButton(
                label: context.t('استيراد {0} صف', [_preview!.intOr('toImport')]),
                icon: LucideIcons.download,
                phase: _busy ? ButtonPhase.loading : ButtonPhase.idle,
                onPressed: _preview!.intOr('toImport') == 0 || (_mode == 'atomic' && _preview!.intOr('errors') > 0) ? null : _commit,
              ),
              if (_mode == 'atomic' && _preview!.intOr('errors') > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('صحّح الأخطاء في الملف، أو اختر «الصفوف الصحيحة فقط».'), style: TextStyle(fontSize: 12, color: p.warning))),
            ],
          ],
        ],
      ]),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.pv});

  final Json pv;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final problems = pv.list('rows').where((r) => r.text('status') != 'valid').take(30).toList();
    final missing = pv.objOr('missing');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StatGrid(children: [
        StatTile(label: context.t('الصفوف'), child: Text(context.count(pv.intOr('total')))),
        StatTile(label: context.t('سيُستورد'), child: Text(context.count(pv.intOr('toImport')), style: TextStyle(color: p.income))),
        StatTile(label: context.t('أخطاء'), child: Text(context.count(pv.intOr('errors')), style: TextStyle(color: pv.intOr('errors') > 0 ? p.expense : null))),
        StatTile(label: context.t('مكرر'), child: Text(context.count(pv.intOr('duplicates')))),
      ]),
      if (missing.strings('categories').isNotEmpty || missing.strings('incomeSources').isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: InfoCard(text: context.t('غير موجودة في حسابك: {0}', [[...missing.strings('categories'), ...missing.strings('incomeSources')].join('، ')]), icon: LucideIcons.tags, tone: p.warning)),
      if (problems.isNotEmpty) ...[
        PageHeading(context.t('صفوف تحتاج انتباهك')),
        FigureCard(children: [
          for (final r in problems)
            FigureRow(
              label: context.t('صف {0}', [r.intOr('row')]),
              hint: [for (final m in r.list('messages')) context.t(m.text('text'))].join(' · '),
              value: ToneBadge(label: context.t(switch (r.text('status')) { 'error' => 'خطأ', 'duplicate' => 'مكرر', _ => 'تنبيه' }), tone: r.text('status') == 'error' ? Tone.bad : Tone.warn),
            ),
        ]),
      ],
    ]);
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.r, required this.onAnother});

  final Json r;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ok = r.text('status') == 'completed';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EmptyCard(
        icon: ok ? LucideIcons.circleCheck : LucideIcons.triangleAlert,
        title: context.t(ok ? 'تم الاستيراد' : (_batchStatusLabels[r.text('status')] ?? r.text('status'))),
        text: context.t('استُورد {0} · تُخطّي {1} · فشل {2}', [r.intOr('imported'), r.intOr('skipped'), r.intOr('failed')]),
        action: OutlinedButton(onPressed: onAnother, child: Text(context.t('استيراد ملف آخر'))),
      ),
      if (r['errorMessage'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t(r.text('errorMessage')), style: TextStyle(color: p.expense))),
      if (r.strings('createdCategories').isNotEmpty || r.strings('createdIncomeSources').isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('أُنشئ: {0}', [[...r.strings('createdCategories'), ...r.strings('createdIncomeSources')].join('، ')]), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
      FootNote(context.t('يمكنك التراجع عن الاستيراد من سجل الاستيراد.')),
    ]);
  }
}

class ImportHistoryScreen extends StatelessWidget {
  const ImportHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.imports;
    return PlanningScaffold(
      title: context.t('سجل الاستيراد'),
      body: ServerView<List<Json>>(
        load: repo.history,
        builder: (context, list, _) {
          final p = context.palette;
          if (list.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.history, title: context.t('لم تستورد أي ملف بعد'))]);
          return ListView(padding: const EdgeInsets.all(16), children: [
            FigureCard(children: [
              for (final b in list)
                FigureRow(
                  label: b.text('fileName'),
                  hint: [context.timestamp(b.time('createdAt')), context.t('{0} من {1} صف', [b.intOr('rowsImported'), b.intOr('rowsTotal')]), context.t(_batchStatusLabels[b.text('status')] ?? b.text('status'))].join(' · '),
                  value: b.flag('canUndo')
                      ? TextButton(
                          onPressed: () async {
                            if (!await confirmAction(context, title: context.t('التراجع عن الاستيراد'), message: context.t('تُحذف كل السجلات التي أضافها هذا الاستيراد وتعود الأرصدة كما كانت.'), confirmLabel: context.t('تراجع'))) return;
                            if (context.mounted) await runAction(context, () => repo.undo(b.intOr('id')), 'تم التراجع عن الاستيراد');
                          },
                          child: Text(context.t('تراجع'), style: TextStyle(color: p.expense)),
                        )
                      : const SizedBox.shrink(),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
