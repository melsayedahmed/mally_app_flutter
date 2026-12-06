import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/palette.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../ui/widgets/states.dart';
import '../../../ui/widgets/surfaces.dart';
import '../transactions_controller.dart';

/// The month's income, expenses and net (web MonthSummary of the phone page),
/// from the same monthly report as the desktop. Nothing is calculated here.
class TxMonthSummary extends StatelessWidget {
  const TxMonthSummary({super.key, required this.state, required this.periodLabel, required this.demo, required this.onRetry});

  final SummaryState state;
  final String periodLabel;
  final bool demo;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = this.state;
    return Semantics(
      container: true,
      label: context.t('ملخص {0}', [periodLabel]),
      child: GlassSurface(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: AnimatedSize(
          duration: context.motion(Motion.medium),
          curve: Motion.easeOutSoft,
          alignment: Alignment.topCenter,
          child: switch (state) {
            SummaryLoading() => const Shimmer(child: SizedBox(height: 74, child: Row(children: [Expanded(child: _CellBone()), SizedBox(width: 10), Expanded(child: _CellBone()), SizedBox(width: 10), Expanded(child: _CellBone())]))),
            SummaryFailed() => Row(
                children: [
                  Icon(LucideIcons.cloudOff, size: 18, color: p.textMuted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(context.t('تعذر تحميل ملخص الشهر'), style: TextStyle(fontSize: 13, color: p.textMuted))),
                  Pressable(
                    onTap: onRetry,
                    scale: 0.94,
                    child: SizedBox(height: 44, child: Center(child: Text(context.t('إعادة المحاولة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.brandText)))),
                  ),
                ],
              ),
            SummaryReady(:final totals, :final stale) => AnimatedOpacity(
                opacity: stale ? 0.55 : 1,
                duration: context.motion(Motion.fast),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (demo) ...[
                      Align(alignment: AlignmentDirectional.centerStart, child: DotBadge(label: context.t('بيانات تجريبية'), background: p.warningSoft, foreground: p.warning, height: 22, fontSize: 10.5)),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _Cell(label: context.t('الدخل'), amount: totals.totalIncome, color: p.income)),
                        const SizedBox(width: 10),
                        Expanded(child: _Cell(label: context.t('المصروفات'), amount: totals.totalExpenses, color: p.expense)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Cell(
                            label: context.t('الصافي'),
                            amount: totals.net,
                            signed: true,
                            color: totals.net.isNegative ? p.expense : (totals.net.isPositive ? p.income : p.textStrong),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(context.t('صافي الشهر = الدخل − المصروفات · لا يشمل التحويلات والسلف والديون'), style: TextStyle(fontSize: 11, height: 1.6, color: p.textMuted)),
                  ],
                ),
              ),
          },
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.amount, required this.color, this.signed = false});

  final String label;
  final Money amount;
  final Color color;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width >= 390 ? 16.0 : 15.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.palette.textMuted)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(amount, signed: signed, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color)),
        ),
      ],
    );
  }
}

class _CellBone extends StatelessWidget {
  const _CellBone();

  @override
  Widget build(BuildContext context) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [SkeletonBox(width: 50, height: 11), SizedBox(height: 8), SkeletonBox(height: 18)],
      );
}
