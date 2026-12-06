import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/dashboard/dashboard_models.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../ui/widgets/surfaces.dart';

/// The month at a glance (web MonthSummary), as the screen's hero: the
/// wallets' total counting up, card debt, the month's status and net, income
/// and expenses with their trend, and the expenses-against-income bar.
/// Nothing is calculated here except bar widths (presentation geometry).
/// Demo figures carry a «بيانات تجريبية» badge on the card itself.
class MonthSummaryCard extends StatelessWidget {
  const MonthSummaryCard({super.key, required this.data, required this.onIncome, required this.onExpenses, required this.onCards, this.countUp = true});

  final DashboardData data;

  /// Count the figures up from zero (the first load only).
  final bool countUp;
  final VoidCallback onIncome;
  final VoidCallback onExpenses;
  final VoidCallback onCards;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final heroSize = width >= 430 ? 40.0 : (width >= 360 ? 36.0 : 31.0);
    final periodLabel = context.monthLabel(data.year, data.month);
    final status = switch (data.savingsState) {
      SavingsState.deficit => (context.t('عجز في {0}', [periodLabel]), p.expenseSoft, p.expense),
      SavingsState.breakEven => (context.t('{0}: الدخل يساوي المصروفات', [periodLabel]), p.neutralSoft, p.textMuted),
      SavingsState.saving => (context.t('ادخار في {0}', [periodLabel]), p.incomeSoft, p.income),
    };
    final share = data.monthlyExpenses.shareOf(data.monthlyIncome) * 100;
    final barColor = data.monthlyExpenses > data.monthlyIncome
        ? MallyColors.rose500
        : share >= 80
            ? MallyColors.amber500
            : (p.isDark ? MallyColors.brand400 : MallyColors.brand600);

    return Semantics(
      container: true,
      label: context.t('ملخص الشهر'),
      child: HeroSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(context.t('إجمالي أرصدة المحافظ'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted))),
                if (data.isDemo) ...[DotBadge(label: context.t('بيانات تجريبية'), background: p.warningSoft, foreground: p.warning, height: 24, fontSize: 11), const SizedBox(width: 6)],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.brandText.withValues(alpha: 0.18))),
                  child: Text(data.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText, letterSpacing: 0.4)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedMoneyText(data.totalWalletBalance, countUp: countUp, style: TextStyle(fontSize: heroSize, fontWeight: FontWeight.w800, height: 1.2, color: p.textStrong, letterSpacing: -0.8)),
            ),
            if (data.creditCardDebt.isPositive)
              Pressable(
                onTap: onCards,
                scale: 0.98,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Icon(LucideIcons.creditCard, size: 15, color: p.cardDebt),
                      Text(context.t('مديونية البطاقات'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.cardDebt)),
                      MoneyText(data.creditCardDebt, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.cardDebt)),
                      Text('· ${context.t('غير محسوبة في الأرصدة')}', style: TextStyle(fontSize: 11, color: p.textMuted)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DotBadge(label: status.$1, background: status.$2, foreground: status.$3, height: 30, fontSize: 13),
                MoneyText(data.net, signed: true, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: data.net.isNegative ? p.expense : (data.net.isPositive ? p.income : p.text))),
              ],
            ),
            const SizedBox(height: 8),
            Text(context.t('صافي الشهر = الدخل − المصروفات · لا يشمل التحويلات والسلف والديون'), style: TextStyle(fontSize: 11, height: 1.6, color: p.textMuted)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _FlowTile(label: context.t('دخل الشهر'), icon: LucideIcons.arrowDownLeft, amount: data.monthlyIncome, color: p.income, soft: p.incomeSoft, trend: data.incomeTrend, countUp: countUp, onTap: onIncome)),
                const SizedBox(width: 10),
                Expanded(child: _FlowTile(label: context.t('مصروفات الشهر'), icon: LucideIcons.arrowUpRight, amount: data.monthlyExpenses, color: p.expense, soft: p.expenseSoft, trend: data.expensesTrend, countUp: countUp, onTap: onExpenses)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    data.monthlyIncome.isZero ? context.t('لا يوجد دخل مسجل هذا الشهر.') : context.t('المصروفات من الدخل'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textMuted),
                  ),
                ),
                Text('${context.t('نسبة الادخار')} ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textMuted)),
                Text(
                  data.savingsRatePercent == null ? '—' : '${data.savingsRatePercent}%',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textStrong, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
            const SizedBox(height: 8),
            UsageBar(fraction: data.monthlyIncome.isZero ? 0 : share / 100, color: barColor, delay: const Duration(milliseconds: 200)),
          ],
        ),
      ),
    );
  }
}

/// Income or expenses for the month: a pressable glass tile with its trend.
class _FlowTile extends StatelessWidget {
  const _FlowTile({required this.label, required this.icon, required this.amount, required this.color, required this.soft, required this.trend, required this.countUp, required this.onTap});

  final String label;
  final IconData icon;
  final Money amount;
  final Color color;
  final Color soft;
  final Trend trend;
  final bool countUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final amountSize = MediaQuery.sizeOf(context).width >= 360 ? 17.0 : 15.0;
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.selection,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0x0DFFFFFF) : Colors.white.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : MallyColors.slate200.withValues(alpha: 0.8)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Two lines' room for the label, so both tiles keep the same height
            // whether a label wraps (English) or not — no intrinsic measuring.
            SizedBox(
              height: 33,
              child: Row(
                children: [
                  IconTile(icon: icon, background: soft, foreground: color, size: 26, iconSize: 15, radius: 9),
                  const SizedBox(width: 7),
                  Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w600, color: p.textMuted))),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedMoneyText(amount, countUp: countUp, style: TextStyle(fontSize: amountSize, fontWeight: FontWeight.w800, color: color)),
            ),
            const SizedBox(height: 8),
            TrendChip(trend: trend),
          ],
        ),
      ),
    );
  }
}

/// Change against the previous month (web Trend, compact): green when the change is good, rose when not.
class TrendChip extends StatelessWidget {
  const TrendChip({super.key, required this.trend});

  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (trend.direction == TrendDirection.same || trend.changePercent == null) {
      return Semantics(
        label: context.t('بدون تغيير'),
        child: ExcludeSemantics(child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(LucideIcons.minus, size: 14, color: p.textFaint), Text(' —', style: TextStyle(fontSize: 12, color: p.textFaint))])),
      );
    }
    final (bg, fg) = switch (trend.favorable) {
      null => (p.neutralSoft, p.textMuted),
      true => (p.incomeSoft, p.income),
      false => (p.expenseSoft, p.expense),
    };
    final up = trend.direction == TrendDirection.up;
    return Semantics(
      label: '${context.t(up ? 'ارتفاع' : 'انخفاض')} ${trend.changePercent}%',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Financial direction arrows are never mirrored (they carry meaning, not reading order).
              Icon(up ? LucideIcons.arrowUpLeft : LucideIcons.arrowDownLeft, size: 14, color: fg),
              const SizedBox(width: 3),
              Text('${trend.changePercent}%', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg, fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
        ),
      ),
    );
  }
}
