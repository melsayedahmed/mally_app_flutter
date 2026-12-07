import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/freelance/freelance_repository.dart' show freelanceObligationStatusLabels;
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/glass.dart';
import '../freelance/freelance_screens.dart' show ProjectScreen;
import '../parity/parity_kit.dart' show sinceLabel;
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, moneyLabel;
import 'extras_kit.dart';

// «الدفعات» of freelance work (web /freelance/payments): every payment obligation of every
// project, filtered by status; each opens its receipts and reversals.

const _filters = [
  ('open', 'غير محصّلة'),
  ('upcoming', 'قادمة ومستحقة'),
  ('partially_paid', 'مدفوعة جزئياً'),
  ('overdue', 'متأخرة'),
  ('paid', 'مدفوعة'),
  ('cancelled', 'ملغاة'),
  ('all', 'الكل'),
];

bool _matches(String filter, Json o) {
  final s = o.text('status');
  return switch (filter) {
    'open' => s != 'paid' && s != 'cancelled',
    'upcoming' => s == 'scheduled' || s == 'due',
    'partially_paid' => s == 'partially_paid' || (s == 'overdue' && Money.parse(o.text('collected', '0')).isPositive),
    'overdue' => s == 'overdue',
    'paid' => s == 'paid',
    'cancelled' => s == 'cancelled',
    _ => true,
  };
}

Tone obligationTone(String s) => switch (s) { 'paid' => Tone.good, 'overdue' => Tone.bad, 'due' || 'partially_paid' => Tone.warn, 'cancelled' => Tone.neutral, _ => Tone.brand };

/// The payments list (the freelance page's «الدفعات» tab).
class FreelancePaymentsView extends StatefulWidget {
  const FreelancePaymentsView({super.key});

  @override
  State<FreelancePaymentsView> createState() => _FreelancePaymentsViewState();
}

class _FreelancePaymentsViewState extends State<FreelancePaymentsView> {
  String _filter = 'open';

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return ServerView<List<Json>>(
      load: repo.obligations,
      builder: (context, all, _) {
        final p = context.palette;
        final rows = [for (final o in all) if (_matches(_filter, o)) o]..sort((a, b) => a.text('dueDate').compareTo(b.text('dueDate')));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (k, l) in _filters) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoicePill(label: context.t(l), selected: _filter == k, onTap: () => setState(() => _filter = k))),
            ]),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            EmptyCard(icon: LucideIcons.handCoins, title: context.t('لا دفعات هنا'))
          else
            GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.divider),
                  _ObligationRow(o: rows[i]),
                ],
              ]),
            ),
        ]);
      },
    );
  }
}

class _ObligationRow extends StatelessWidget {
  const _ObligationRow({required this.o});

  final Json o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final due = dayOf(o['dueDate']);
    return InkWell(
      onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => _ObligationSheet(id: o.intOr('id'))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.text('description'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text('${o.text('projectName')} · ${o.text('clientName')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
              const SizedBox(height: 4),
              Row(children: [
                if (due != null) Text(context.longDate(due), style: TextStyle(fontSize: 12, color: p.textFaint)),
                const SizedBox(width: 8),
                ToneBadge(label: context.t(freelanceObligationStatusLabels[o.text('status')] ?? o.text('status')), tone: obligationTone(o.text('status'))),
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(moneyLabel(context, Money.parse(o.text('remaining', '0'))), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(context.t('من {0}', [moneyLabel(context, Money.parse(o.text('amount', '0')))]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          ]),
        ]),
      ),
    );
  }
}

class _ObligationSheet extends StatelessWidget {
  const _ObligationSheet({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: ServerView<Json>(
        load: () => repo.obligation(id),
        builder: (context, o, _) {
          final p = context.palette;
          final receipts = [for (final r in (o['receipts'] as List? ?? const [])) r as Json];
          Widget figure(String label, String key, {Color? color}) => Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t(label), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                  Text(moneyLabel(context, Money.parse(o.text(key, '0'))), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color ?? p.textStrong)),
                ]),
              );
          final due = dayOf(o['dueDate']);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            Text(o.text('description'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text('${o.text('projectName')} · ${o.text('clientName')}', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            const SizedBox(height: 12),
            GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [figure('المبلغ', 'amount'), figure('المحصّل', 'collected', color: p.income), figure('المتبقي', 'remaining')]),
                const SizedBox(height: 10),
                Row(children: [
                  Text(context.t('الاستحقاق'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const SizedBox(width: 8),
                  if (due != null) Text(context.longDate(due), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                  const Spacer(),
                  ToneBadge(label: context.t(freelanceObligationStatusLabels[o.text('status')] ?? o.text('status')), tone: obligationTone(o.text('status'))),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            Text(context.t('التحصيلات والتراجعات'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
            const SizedBox(height: 8),
            if (receipts.isEmpty)
              Text(context.t('لا تحصيلات بعد'), style: TextStyle(color: p.textMuted))
            else
              for (final r in receipts) _Receipt(r: r),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.folderKanban, size: 16),
              label: Text(context.t('فتح المشروع لتسجيل تحصيل أو تراجع')),
              onPressed: () {
                Navigator.pop(context);
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProjectScreen(id: o.intOr('projectId'))));
              },
            ),
          ]);
        },
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.r});

  final Json r;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reversed = r['reversedAt'] != null;
    final date = dayOf(r['date']);
    final reversedAt = reversed ? DateTime.tryParse(r.text('reversedAt'))?.toLocal() : null;
    return Opacity(
      opacity: reversed ? 0.7 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (date != null) Text(context.longDate(date), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                ToneBadge(
                  label: r.text('method') == 'wallet' ? context.t('إلى {0}', [r['walletName'] as String? ?? context.t('محفظة')]) : context.t('بدون محفظة'),
                  tone: r.text('method') == 'wallet' ? Tone.brand : Tone.neutral,
                ),
                if (reversedAt != null) ToneBadge(label: context.t('تم التراجع عنه {0}', [sinceLabel(context, reversedAt)]), tone: Tone.neutral),
              ]),
              if (r['reversalReason'] != null) Text(context.t(' · السبب: {0}', [r.text('reversalReason')]).trim(), style: TextStyle(fontSize: 12, color: p.textMuted)),
            ]),
          ),
          Text(
            moneyLabel(context, Money.parse(r.text('amount', '0'))),
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: reversed ? p.textFaint : p.textStrong, decoration: reversed ? TextDecoration.lineThrough : null),
          ),
        ]),
      ),
    );
  }
}
