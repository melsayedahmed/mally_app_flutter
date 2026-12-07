import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';
import '../wealth/kit.dart' show EmptyCard, moneyLabel;
import 'extras_kit.dart';

/// «تقرير الذهب» (web /gold/report): the gold or silver held now at today's prices with
/// all the realized profit so far, then the purchases and sales of a period — per day,
/// month or year — and every matching purchase and sale with its cost and realized profit.
/// The server computes every figure.
class GoldReportScreen extends StatefulWidget {
  const GoldReportScreen({super.key, this.metal = 'gold'});

  final String metal;

  @override
  State<GoldReportScreen> createState() => _GoldReportScreenState();
}

class _GoldReportScreenState extends State<GoldReportScreen> {
  late String _metal = widget.metal;
  String _period = 'all';
  String _type = 'all';
  int? _karat;
  String _granularity = 'month';

  Map<String, Object?> get _filters {
    final now = DateTime.now();
    final from = switch (_period) { 'month' => DateTime(now.year, now.month), 'year' => DateTime(now.year), _ => null };
    return {
      'metal': _metal,
      'type': _type,
      'granularity': _granularity,
      if (_karat != null) 'karat': _karat,
      if (from != null) 'from': isoDay(from),
      if (from != null) 'to': isoDay(now),
    };
  }

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.extras;
    final silver = _metal == 'silver';
    return PlanningScaffold(
      title: context.t('تقرير الذهب'),
      body: ServerView<Json>(
        reloadKey: Object.hashAll([_metal, _period, _type, _karat, _granularity]),
        load: () => repo.goldReport(_filters),
        builder: (context, r, _) {
          final p = context.palette;
          final holdings = r.objOr('holdings');
          final realized = r.objOr('realizedAllTime');
          final totals = r.objOr('totals');
          final periods = [for (final e in (r['periods'] as List? ?? const [])) e as Json];
          final rows = [for (final e in (r['rows'] as List? ?? const [])) e as Json];
          Money m(Json j, String k) => Money.parse(j.text(k, '0'));
          Widget pills<T>(List<(T, String)> options, T value, ValueChanged<T> on) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (v, l) in options) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoicePill(label: context.t(l), selected: value == v, onTap: () => on(v))),
                ]),
              );
          return ListView(padding: const EdgeInsets.all(16), children: [
            Segmented<String>(options: [('gold', context.t('الذهب')), ('silver', context.t('الفضة'))], value: _metal, onChanged: (v) => setState(() {
                  _metal = v;
                  _karat = null;
                })),
            const SizedBox(height: 14),
            // ---- performance: not filtered
            Text(context.t('الأداء الإجمالي'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(
              context.t(silver ? 'الفضة المملوكة بأسعار اليوم، وكل الربح المحقق حتى الآن — لا يتأثران بعوامل التصفية' : 'الذهب المملوك بأسعار اليوم، وكل الربح المحقق حتى الآن — لا يتأثران بعوامل التصفية'),
              style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
            ),
            const SizedBox(height: 10),
            _Figures(items: [
              (context.t(silver ? 'الفضة المملوكة' : 'الذهب المملوك'), context.t('{0} جم', [holdings.text('totalGrams', '0')]), null, null),
              (context.t('القيمة الحالية التقديرية'), moneyLabel(context, m(holdings, 'estimatedCurrentValue')), null, '${context.t('التكلفة')} ${moneyLabel(context, m(holdings, 'totalInvested'))}'),
              (context.t('الربح غير المحقق'), moneyLabel(context, m(holdings, 'totalProfit'), signed: true), _tone(p, m(holdings, 'totalProfit')), context.t('القيمة الحالية − تكلفة المملوك (القطع المُقيّمة)')),
              (context.t('الربح المحقق (كل الفترات)'), moneyLabel(context, m(realized, 'realizedProfit'), signed: true), _tone(p, m(realized, 'realizedProfit')), context.t('{0} عملية بيع', [realized.intOr('saleCount')])),
              (context.t('المحقق + غير المحقق'), moneyLabel(context, Money.parse(r.text('combinedProfit', '0')), signed: true), _tone(p, Money.parse(r.text('combinedProfit', '0'))), null),
            ]),
            const SizedBox(height: 18),
            // ---- filters
            pills<String>([('month', 'هذا الشهر'), ('year', 'هذا العام'), ('all', 'كل الفترات')], _period, (v) => setState(() => _period = v)),
            const SizedBox(height: 8),
            pills<String>([('all', 'الشراء والبيع'), ('buy', 'الشراء فقط'), ('sell', 'البيع فقط')], _type, (v) => setState(() => _type = v)),
            const SizedBox(height: 8),
            pills<int?>([(null, 'كل الأعيرة'), for (final k in silver ? const [999, 925, 900, 800] : const [24, 22, 21, 18]) (k, silver ? '$k' : '$k K')], _karat, (v) => setState(() => _karat = v)),
            const SizedBox(height: 14),
            Text(context.t('في الفترة المحددة'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(context.t('حسب عوامل التصفية أعلاه'), style: TextStyle(fontSize: 12, color: p.textMuted)),
            const SizedBox(height: 10),
            _Figures(items: [
              (context.t('المشتريات'), moneyLabel(context, m(totals, 'purchaseCost')), null, context.t('{0} عملية · {1} جم', [totals.intOr('purchaseCount'), totals.text('purchaseGrams', '0')])),
              (context.t('صافي المبيعات'), moneyLabel(context, m(totals, 'netProceeds')), null, context.t('{0} عملية · إجمالي {1} − خصومات {2}', [totals.intOr('saleCount'), moneyLabel(context, m(totals, 'grossProceeds')), moneyLabel(context, m(totals, 'saleFees'))])),
              (context.t(silver ? 'تكلفة الفضة المباعة' : 'تكلفة الذهب المباع'), moneyLabel(context, m(totals, 'costOfSold')), null, context.t('{0} جم مباع', [totals.text('saleGrams', '0')])),
              (
                context.t('الربح المحقق'),
                moneyLabel(context, m(totals, 'realizedProfit'), signed: true),
                _tone(p, m(totals, 'realizedProfit')),
                totals.intOr('unavailableCount') > 0 ? context.t('{0} بيع بلا قطعة معروفة غير محسوب', [totals.intOr('unavailableCount')]) : context.t('صافي المتحصل − تكلفة المباع'),
              ),
            ]),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t(switch (_granularity) { 'day' => 'الملخص اليومي', 'year' => 'الملخص السنوي', _ => 'الملخص الشهري' }), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text(context.t('المشتريات والمبيعات والربح المحقق لكل فترة'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Segmented<String>(options: [('day', context.t('يومي')), ('month', context.t('شهري')), ('year', context.t('سنوي'))], value: _granularity, onChanged: (v) => setState(() => _granularity = v)),
            const SizedBox(height: 10),
            if (periods.isEmpty)
              EmptyCard(icon: LucideIcons.chartColumn, title: context.t('لا توجد عمليات في هذه الفترة'), text: context.t('غيّر الفترة أو عوامل التصفية.'))
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = periods.length - 1; i >= 0; i--) ...[
                    if (i < periods.length - 1) Divider(height: 1, color: p.divider),
                    _PeriodRow(period: periods[i], granularity: _granularity),
                  ],
                ]),
              ),
            const SizedBox(height: 18),
            Text(context.t('العمليات'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
            Text(context.t('كل عملية شراء وبيع مطابقة، مع المحفظة وتكلفة المباع والربح المحقق لكل بيع'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              EmptyCard(icon: LucideIcons.gem, title: context.t('لا توجد عمليات مطابقة'))
            else
              GlassSurface(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: p.divider),
                    _ReportRow(row: rows[i], silver: silver),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

Color? _tone(MallyPalette p, Money m) => m.isPositive ? p.income : (m.isNegative ? p.expense : null);

class _Figures extends StatelessWidget {
  const _Figures({required this.items});

  /// Label, value, value colour, hint.
  final List<(String, String, Color?, String?)> items;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Divider(height: 1, color: p.divider),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(items[i].$1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                  if (items[i].$4 != null) Text(items[i].$4!, style: TextStyle(fontSize: 11.5, height: 1.4, color: p.textFaint)),
                ]),
              ),
              const SizedBox(width: 10),
              Text(items[i].$2, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: items[i].$3 ?? p.textStrong)),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _PeriodRow extends StatelessWidget {
  const _PeriodRow({required this.period, required this.granularity});

  final Json period;
  final String granularity;

  String _label(BuildContext context) {
    final key = period.text('key');
    final parts = key.split('-').map(int.tryParse).toList();
    if (granularity == 'year' || parts.length == 1) return key;
    if (granularity == 'month' || parts.length == 2) return context.monthLabel(parts[0] ?? 0, parts[1] ?? 1);
    final d = dayOf(key);
    return d == null ? key : context.longDate(d);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final profit = Money.parse(period.text('realizedProfit', '0'));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_label(context), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong))),
          Text(moneyLabel(context, profit, signed: true), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _tone(p, profit) ?? p.textStrong)),
        ]),
        const SizedBox(height: 3),
        Text(
          '${context.t('شراء')}: ${moneyLabel(context, Money.parse(period.text('purchaseCost', '0')))} (${context.t('{0} جم', [period.text('purchaseGrams', '0')])})  ·  '
          '${context.t('بيع')}: ${moneyLabel(context, Money.parse(period.text('netProceeds', '0')))} (${context.t('{0} جم', [period.text('saleGrams', '0')])})',
          style: TextStyle(fontSize: 12, color: p.textMuted),
        ),
      ]),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.row, required this.silver});

  final Json row;
  final bool silver;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final buy = row.text('kind') == 'buy';
    final date = dayOf(row['date']);
    final profit = row['realizedProfit'] == null ? null : Money.parse(row.text('realizedProfit'));
    final karat = silver ? '${row.intOr('karat')}' : '${row.intOr('karat')}K';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ToneBadge(label: context.t(buy ? 'شراء' : 'بيع'), tone: buy ? Tone.brand : Tone.warn),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${context.t('{0} جم', [row.text('weightGrams')])} · $karat', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
            Text(
              [if (date != null) context.longDate(date), row['walletName'] as String? ?? context.t('بدون محفظة'), if (row['description'] != null) row.text('description')].join(' · '),
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
            Text('${context.t('سعر الجرام')}: ${moneyLabel(context, Money.parse(row.text('unitPrice', '0')))}', style: TextStyle(fontSize: 11.5, color: p.textFaint)),
            if (!buy)
              Text(
                row['costOfSold'] == null
                    ? '${context.t('تكلفة المباع')}: ${context.t('غير متاح')}'
                    : '${context.t('تكلفة المباع')}: ${moneyLabel(context, Money.parse(row.text('costOfSold')))}',
                style: TextStyle(fontSize: 11.5, color: p.textFaint),
              ),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(moneyLabel(context, Money.parse(row.text('total', '0'))), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong)),
          if (profit != null) Text(moneyLabel(context, profit, signed: true), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _tone(p, profit) ?? p.textMuted)),
        ]),
      ]),
    );
  }
}
