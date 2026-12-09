import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/palette.dart';
import '../../../data/dashboard/dashboard_models.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/money_text.dart';
import '../../wealth/kit.dart' show moneyLabel;

/// «المصروف اليومي» on the home page (the web's ExpenseCalendar): today's expenses and the month's highest day, then
/// the month day by day on a Saturday-first grid, each day shaded by how much was spent. A tap on a day says its
/// total and how many expenses. Expenses only, from the server's overview.
class DailySpendingCard extends StatelessWidget {
  const DailySpendingCard({super.key, required this.days, required this.currency, this.today});

  final List<DaySpending> days;
  final String currency;

  /// Defaults to now (tests pass a day).
  final DateTime? today;

  /// 0 (nothing) … 4 (the highest days), as the web's `level`.
  static int level(Money total, Money max) {
    if (total.isZero || max.isZero) return 0;
    final r = total.shareOf(max);
    if (r <= 0.25) return 1;
    if (r <= 0.5) return 2;
    if (r <= 0.75) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = today ?? DateTime.now();
    var max = Money.zero;
    DaySpending? peak;
    for (final d in days) {
      if (d.total > max) {
        max = d.total;
        peak = d;
      }
    }
    final first = days.first.date;
    final current = first.year == now.year && first.month == now.month;
    final todays = current ? days.where((d) => d.date.day == now.day).firstOrNull : null;
    // Saturday first: DateTime.weekday is 1 (Monday) … 7 (Sunday); Saturday (6) → column 0.
    final offset = (first.weekday + 1) % 7;
    final cells = <DaySpending?>[...List.filled(offset, null), ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final english = context.isEnglish;
    final labels = [
      for (var i = 0; i < 7; i++)
        () {
          final name = context.weekday(DateTime(2026, 1, 3 + i)); // 3 January 2026 is a Saturday
          return english ? name.substring(0, name.length < 3 ? name.length : 3) : name.replaceFirst('ال', '').substring(0, 2);
        }(),
    ];
    final shades = [p.neutralSoft, p.expense.withValues(alpha: 0.14), p.expense.withValues(alpha: 0.3), p.expense.withValues(alpha: 0.55), p.expense.withValues(alpha: 0.85)];
    String cents(Money m) => m.formatAbs().replaceFirst(RegExp(r'\.0+$'), '');

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (current)
            Expanded(
              child: _Figure(
                label: context.t('مصروف النهارده'),
                hint: todays == null || todays.count == 0 ? context.t('مفيش مصروفات لسه') : context.t('{0} عملية', [todays.count]),
                child: MoneyText(todays?.total ?? Money.zero, currency: currency, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p.textStrong)),
              ),
            ),
          if (current) const SizedBox(width: 10),
          Expanded(
            child: _Figure(
              label: context.t('أعلى يوم'),
              hint: peak == null ? context.t('لا توجد مصروفات في هذا الشهر') : '${context.weekday(peak.date)} ${context.shortDate(peak.date)}',
              child: peak == null ? Text('—', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p.textStrong)) : MoneyText(peak.total, currency: currency, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p.textStrong)),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final l in labels) Expanded(child: Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.textFaint))),
        ]),
        const SizedBox(height: 4),
        for (var w = 0; w < cells.length; w += 7)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              for (var i = w; i < w + 7; i++) ...[
                if (i > w) const SizedBox(width: 4),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: cells[i] == null
                        ? const SizedBox.shrink()
                        : () {
                            final d = cells[i]!;
                            final lv = level(d.total, max);
                            final ink = lv >= 3 ? Colors.white : p.text;
                            final isToday = current && d.date.day == now.day;
                            return Tooltip(
                              triggerMode: TooltipTriggerMode.tap,
                              message: context.t('{0} {1}: {2} ({3} عملية)', [context.weekday(d.date), context.shortDate(d.date), moneyLabel(context, d.total, currency: currency), d.count]),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: shades[lv],
                                  borderRadius: BorderRadius.circular(7),
                                  border: isToday ? Border.all(color: p.brandText, width: 1.5) : null,
                                ),
                                // A Stack, never a Column: on a 320 dp phone a cell is ~33 px, and the day and the amount must fit.
                                child: Stack(children: [
                                  Align(
                                    alignment: AlignmentDirectional.topStart,
                                    child: Text('${d.date.day}', style: TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w800, color: ink)),
                                  ),
                                  if (d.count > 0)
                                    Align(
                                      alignment: AlignmentDirectional.bottomEnd,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(cents(d.total), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 9.5, height: 1.1, color: ink)),
                                      ),
                                    ),
                                ]),
                              ),
                            );
                          }(),
                  ),
                ),
              ],
            ]),
          ),
        const SizedBox(height: 2),
        Text(context.t('المصروفات فقط · الأسبوع يبدأ السبت · اضغط على أي يوم لتفاصيله'), style: TextStyle(fontSize: 11, color: p.textFaint)),
      ]),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.child, required this.hint});

  final String label;
  final Widget child;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 2),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child),
        Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.textFaint)),
      ]),
    );
  }
}
