import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/reports/reports_repository.dart';

/// Income and expenses series colours, validated as a pair (CVD separation,
/// lightness band, contrast) against each mode's surface: light #047857/#4F46E5,
/// dark #10B981/#6366F1.
(Color, Color) annualSeriesColors(MallyPalette p) => p.isDark ? (const Color(0xFF10B981), const Color(0xFF6366F1)) : (const Color(0xFF047857), const Color(0xFF4F46E5));

/// Income vs expenses per month (web AnnualChart): grouped bars on one axis
/// from zero, a legend, and a tap on a month to read its exact figures (the
/// month table below is the full table view). Bar heights are geometry only:
/// every figure shown is the server's exact amount.
class AnnualChart extends StatefulWidget {
  const AnnualChart({super.key, required this.months, required this.currency, required this.monthName});

  final List<CashflowRow> months;
  final String currency;
  final String Function(int month) monthName;

  @override
  State<AnnualChart> createState() => _AnnualChartState();
}

class _AnnualChartState extends State<AnnualChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (income, expense) = annualSeriesColors(p);
    final max = widget.months.fold<Money>(Money.zero, (m, r) => [m, r.income, r.expenses].reduce((a, b) => a > b ? a : b));
    final sel = _selected == null ? null : widget.months[_selected!];
    Widget legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(context.t(label), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text)),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 16, children: [legend(income, 'الدخل'), legend(expense, 'المصروفات')]),
      const SizedBox(height: 10),
      SizedBox(
        height: 180,
        child: LayoutBuilder(builder: (context, c) {
          final slot = c.maxWidth / 12;
          return Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _BarsPainter(months: widget.months, max: max, income: income, expense: expense, grid: p.isDark ? const Color(0x1AFFFFFF) : const Color(0x14000000), selected: _selected, rtl: Directionality.of(context) == TextDirection.rtl)),
              ),
            ),
            for (var i = 0; i < 12; i++)
              PositionedDirectional(
                start: slot * i,
                top: 0,
                bottom: 0,
                width: slot,
                child: Semantics(
                  button: true,
                  selected: _selected == i,
                  label: '${widget.monthName(i + 1)}: ${context.t('الدخل')} ${widget.months[i].income.formatAbs()}، ${context.t('المصروفات')} ${widget.months[i].expenses.formatAbs()}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selected = _selected == i ? null : i);
                    },
                  ),
                ),
              ),
          ]);
        }),
      ),
      const SizedBox(height: 4),
      Row(children: [
        for (var i = 1; i <= 12; i++)
          Expanded(child: Text(widget.monthName(i).characters.take(3).toString(), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.clip, style: TextStyle(fontSize: 9.5, color: _selected == i - 1 ? p.textStrong : p.textMuted))),
      ]),
      AnimatedSize(
        duration: const Duration(milliseconds: 160),
        child: sel == null
            ? Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('اضغط على شهر لترى أرقامه'), style: TextStyle(fontSize: 11.5, color: p.textFaint)))
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${widget.monthName(sel.month)} · ${context.t('الدخل')} ${sel.income.formatAbs()} · ${context.t('المصروفات')} ${sel.expenses.formatAbs()} · ${context.t('الصافي')} ${sel.net.isNegative ? '−' : ''}${sel.net.formatAbs()}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text),
                ),
              ),
      ),
    ]);
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.months, required this.max, required this.income, required this.expense, required this.grid, required this.selected, required this.rtl});

  final List<CashflowRow> months;
  final Money max;
  final Color income;
  final Color expense;
  final Color grid;
  final int? selected;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height - 1;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in const [0.25, 0.5, 0.75]) {
      canvas.drawLine(Offset(0, baseline * (1 - f)), Offset(size.width, baseline * (1 - f)), gridPaint);
    }
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline), gridPaint..strokeWidth = 1.2);
    if (max.isZero) return;
    final slot = size.width / 12;
    final bar = math.min(12.0, (slot - 8) / 2);
    const gap = 2.0;
    for (var i = 0; i < 12; i++) {
      final m = months[i];
      final center = rtl ? size.width - slot * (i + 0.5) : slot * (i + 0.5);
      final dim = selected != null && selected != i;
      // Income first in reading order: right of the pair in RTL, left in LTR.
      final firstX = rtl ? center + gap / 2 : center - gap / 2 - bar;
      final secondX = rtl ? center - gap / 2 - bar : center + gap / 2;
      _bar(canvas, firstX, bar, baseline, m.income.shareOf(max), dim ? income.withValues(alpha: 0.35) : income);
      _bar(canvas, secondX, bar, baseline, m.expenses.shareOf(max), dim ? expense.withValues(alpha: 0.35) : expense);
    }
  }

  void _bar(Canvas canvas, double x, double width, double baseline, double fraction, Color color) {
    if (fraction <= 0) return;
    final h = math.max(2.0, baseline * fraction.clamp(0.0, 1.0));
    final rect = Rect.fromLTWH(x, baseline - h, width, h);
    canvas.drawRRect(RRect.fromRectAndCorners(rect, topLeft: const Radius.circular(4), topRight: const Radius.circular(4)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.months != months || old.selected != selected || old.income != income || old.rtl != rtl;
}
