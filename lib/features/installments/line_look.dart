import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';

const _lineStatus = {'upcoming': 'قادم', 'due': 'مستحق', 'partial': 'مدفوع جزئياً', 'paid': 'مدفوع', 'overdue': 'متأخر', 'cancelled': 'ملغى'};

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// An installment line's look, as the web's: «مستحق» yellow; on its own due day (its turn, the day its reminder
/// comes) «مستحق اليوم» orange; paid green, late red, partly paid amber, the rest muted. (background, foreground, label)
(Color, Color, String) installmentLineLook(BuildContext context, String status, DateTime dueDate, {DateTime? today}) {
  final p = context.palette;
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (status == 'due') {
    final turn = _sameDay(dueDate, today ?? DateTime.now());
    final fg = turn ? (dark ? const Color(0xFFFB923C) : const Color(0xFFEA580C)) : (dark ? const Color(0xFFFDE047) : const Color(0xFFA16207));
    final bg = turn ? const Color(0x29F97316) : const Color(0x2EEAB308);
    return (bg, fg, turn ? 'مستحق اليوم' : 'مستحق');
  }
  final label = _lineStatus[status] ?? status;
  return switch (status) {
    'paid' => (p.incomeSoft, p.income, label),
    'overdue' => (p.expenseSoft, p.expense, label),
    'partial' => (p.warningSoft, p.warning, label),
    _ => (p.neutralSoft, p.textMuted, label),
  };
}
