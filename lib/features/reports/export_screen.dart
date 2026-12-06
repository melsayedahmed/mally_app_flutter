import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/reports/reports_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';
import 'file_sheet.dart';

const _formats = [
  ('xlsx', 'Excel', 'ورقة ملخص + ورقة لكل نوع بيانات', LucideIcons.fileSpreadsheet),
  ('csv', 'CSV', 'ملف لكل نوع (ZIP عند اختيار أكثر من نوع)', LucideIcons.fileText),
  ('pdf', 'PDF', 'تقرير مالي جاهز للطباعة والمشاركة', LucideIcons.fileType2),
];

/// «تصدير البيانات» (web ExportPanel): the data, the period and the format; the
/// server builds the file from the account's own data, then it is shared,
/// opened or saved on the phone. Plan limits are the server's (its message is shown).
class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  String _scope = 'everything';
  String _range = 'all';
  DateTime? _from;
  DateTime? _to;
  String _format = 'xlsx';
  String? _busy;

  bool get _customInvalid => _range == 'custom' && (_from == null || _to == null || _from!.isAfter(_to!));

  Future<void> _run(String key, String scope, String range, String format) async {
    if (_busy != null) return;
    setState(() => _busy = key);
    final repos = Repos.of(context);
    try {
      await generateAndOffer(context, () => repos.reports.export(format: format, scope: scope, range: range, from: range == 'custom' ? _from : null, to: range == 'custom' ? _to : null));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _pick(bool from) async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: (from ? _from : _to) ?? now, firstDate: DateTime(2000), lastDate: DateTime(now.year + 1, 12, 31));
    if (picked != null) setState(() => from ? _from = picked : _to = picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget heading(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 10), child: Text(context.t(t), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)));
    return PlanningScaffold(
      title: context.t('تصدير البيانات'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          heading('1. البيانات'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in exportScopes) ChoicePill(label: context.t(exportScopeLabels[s]!), selected: _scope == s, onTap: () => setState(() => _scope = s)),
          ]),
          heading('2. الفترة'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in exportRanges) ChoicePill(label: context.t(exportRangeLabels[r]!), selected: _range == r, onTap: () => setState(() => _range = r)),
          ]),
          if (_range == 'custom') ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoicePill(label: '${context.t('من')}: ${_from == null ? '—' : context.longDate(_from!)}', icon: LucideIcons.calendarDays, selected: _from != null, onTap: () => _pick(true)),
              ChoicePill(label: '${context.t('إلى')}: ${_to == null ? '—' : context.longDate(_to!)}', icon: LucideIcons.calendarDays, selected: _to != null, onTap: () => _pick(false)),
            ]),
            if (_from != null && _to != null && _from!.isAfter(_to!)) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('تاريخ النهاية قبل البداية'), style: TextStyle(fontSize: 12, color: p.expense))),
          ],
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('الفترة تنطبق على العمليات المؤرخة. المحافظ والتصنيفات والمركز المالي تُصدَّر كما هي اليوم.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
          heading('3. الصيغة'),
          for (final (key, label, hint, icon) in _formats)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: SelectTile(icon: icon, title: label, hint: context.t(hint), selected: _format == key, multi: false, onTap: () => setState(() => _format = key))),
          const SizedBox(height: 8),
          PrimaryButton(
            label: context.t('إنشاء وتنزيل'),
            icon: LucideIcons.download,
            phase: _busy == 'custom' ? ButtonPhase.loading : ButtonPhase.idle,
            onPressed: _busy != null || _customInvalid ? null : () => _run('custom', _scope, _range, _format),
          ),
          if (_busy != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('جارٍ تجهيز الملف على الخادم…'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: p.textMuted))),
          heading('تصدير سريع'),
          GlassSurface(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (key, label, scope, range, format, icon) in [
                ('all-xlsx', 'تصدير كل البيانات (Excel)', 'everything', 'all', 'xlsx', LucideIcons.fileSpreadsheet),
                ('all-csv', 'كل ملفات CSV (ZIP)', 'everything', 'all', 'csv', LucideIcons.fileArchive),
                ('month-pdf', 'تقرير هذا الشهر (PDF)', 'everything', 'this_month', 'pdf', LucideIcons.fileType2),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                    onPressed: _busy != null ? null : () => _run(key, scope, range, format),
                    icon: _busy == key ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(icon, size: 18),
                    label: Text(context.t(label)),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Notice(tone: Tone.good, icon: LucideIcons.shieldCheck, text: context.t('الملفات تُنشأ على الخادم من بياناتك أنت فقط، ولا تحتوي على كلمات مرور أو بيانات دخول. ملفات CSV بترميز UTF-8 لتظهر العربية صحيحة في Excel.')),
        ],
      ),
    );
  }
}
