import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/dashboard/dashboard_models.dart';
import '../../../data/transactions/transaction_models.dart';
import '../../transactions/widgets/tx_row.dart' show MovementIcon;
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/list_row.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../ui/widgets/surfaces.dart';
import '../../smart/streak_screen.dart';

/// A section title with optional links on the end side (web MobileSection header).
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(child: Semantics(header: true, child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.palette.textStrong, letterSpacing: -0.2)))),
            ...actions,
          ],
        ),
      );
}

/// «الكل ›» — a brand-coloured link; the chevron points the reading way.
class SectionLink extends StatelessWidget {
  const SectionLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.brandText;
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
            DirectionalIcon(LucideIcons.chevronRight, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}

/// «رحلتي المالية» in one row (web JourneyRow): level and title, progress, streak.
class JourneyRow extends StatelessWidget {
  const JourneyRow({super.key, required this.journey, required this.onTap});

  final JourneySummary journey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final points = journey.nextLevelXp == null ? '${journey.totalXp}' : '${journey.totalXp} / ${journey.nextLevelXp}';
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      haptic: PressHaptic.selection,
      child: GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconTile(icon: LucideIcons.trophy, background: p.brandSoft, foreground: p.brandText, size: 40, radius: 13),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.t('المستوى {0}', [journey.level])} · ${context.t(journey.title)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(child: UsageBar(fraction: journey.progress, color: p.isDark ? MallyColors.brand400 : MallyColors.brand600, height: 6, semanticLabel: context.t('التقدم نحو المستوى التالي'), delay: const Duration(milliseconds: 300))),
                      const SizedBox(width: 8),
                      Text(context.t('{0} نقطة', [points]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textMuted, fontFeatures: const [FontFeature.tabularFigures()])),
                    ],
                  ),
                ],
              ),
            ),
            if (MediaQuery.sizeOf(context).width >= 360) ...[const SizedBox(width: 10), InkWell(borderRadius: BorderRadius.circular(99), onTap: () => openStreak(context), child: _StreakPill(days: journey.streakDays))],
            const SizedBox(width: 2),
            DirectionalIcon(LucideIcons.chevronRight, size: 18, color: p.textFaint),
          ],
        ),
      ),
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = p.isDark ? const Color(0xFFFDBA74) : MallyColors.orange700;
    final bg = p.isDark ? const Color(0x1AF97316) : const Color(0xFFFFF7ED);
    // Arabic counted noun as the web's StreakPill: يوم (1) · أيام (2–10) · يوماً (11+).
    final unit = context.isEnglish ? 'days' : (days == 1 ? 'يوم' : (days <= 10 ? 'أيام' : 'يوماً'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: fg.withValues(alpha: 0.22))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.flame, size: 14, color: fg),
          const SizedBox(width: 4),
          Text('$days $unit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg, fontFeatures: const [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}

/// The glass frame for a lazily built list (a sliver): rows are built only as they scroll in.
BoxDecoration glassListDecoration(BuildContext context) {
  final p = context.palette;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    gradient: p.isDark
        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x14FFFFFF), Color(0x08FFFFFF)])
        : const LinearGradient(colors: [Colors.white, Colors.white]),
    border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200.withValues(alpha: 0.8)),
    boxShadow: p.isDark ? null : p.cardShadow,
  );
}

/// «أحدث العمليات» as a sliver: wallet movements of the month, newest first
/// (web RecentActivity), under day headings («اليوم» · «أمس» · «الأحد، 30
/// نوفمبر») so a glance finds a day before a row. Rows are built only as they scroll in.
class RecentActivitySliver extends StatelessWidget {
  const RecentActivitySliver({super.key, required this.entries, required this.onEntry, this.now});

  final List<LedgerMovement> entries;
  final ValueChanged<LedgerMovement> onEntry;

  /// Today, for the headings (tests pin it); the phone's clock by default.
  final DateTime? now;

  static const maxRows = 8;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return SliverToBoxAdapter(child: _EmptyCard(icon: LucideIcons.arrowLeftRight, title: context.t('لا توجد عمليات هذا الشهر')));
    }
    final today = now ?? DateTime.now();
    // A flat list for the lazy builder: a heading (DateTime) before each day's rows (LedgerMovement).
    final items = <Object>[];
    DateTime? day;
    for (final e in entries.take(maxRows)) {
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      if (d != day) items.add(day = d);
      items.add(e);
    }
    return DecoratedSliver(
      decoration: glassListDecoration(context),
      sliver: SliverPadding(
        padding: const EdgeInsets.only(bottom: 4),
        sliver: SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            if (item is DateTime) return _DayHeading(label: context.dayLabel(item, today), first: i == 0);
            final row = _LedgerRow(entry: item as LedgerMovement, onTap: () => onEntry(item));
            return items[i - 1] is LedgerMovement ? Column(mainAxisSize: MainAxisSize.min, children: [const RowDivider(), row]) : row;
          },
        ),
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.label, required this.first});

  final String label;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final heading = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(16, first ? 12 : 14, 16, 2),
      child: Semantics(header: true, child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textMuted))),
    );
    if (first) return heading;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider), heading],
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.entry, required this.onTap});

  final LedgerMovement entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = entry;
    final kind = context.t(e.kind.label);
    return ListRow(
      onTap: onTap,
      leading: MovementIcon(kind: e.kind),
      title: e.description ?? kind,
      // The day is the heading above; the row says what and where.
      subtitle: Text('${e.description == null ? '' : '$kind · '}${e.walletName}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: MoneyText(e.kind.isInflow || e.kind == MovementKind.unknown ? e.amount : -e.amount, signed: e.kind != MovementKind.unknown, currency: e.currency, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: e.kind.isInflow ? p.income : p.text)),
    );
  }
}

/// «القادم»: next payday, the month's association installments, the next certificate return (web UpcomingObligations).
class UpcomingCard extends StatelessWidget {
  const UpcomingCard({super.key, required this.items, required this.onItem});

  final List<UpcomingItem> items;
  final ValueChanged<UpcomingItem> onItem;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (items.isEmpty) return _EmptyCard(icon: LucideIcons.circleCheck, title: context.t('لا توجد التزامات قادمة'));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const RowDivider(),
            _upcomingRow(context, p, items[i]),
          ],
        ],
      ),
    );
  }

  Widget _upcomingRow(BuildContext context, MallyPalette p, UpcomingItem item) {
    final soon = item.daysUntil <= 7;
    return ListRow(
      onTap: () => onItem(item),
      leading: IconTile(
        icon: switch (item.kind) {
          UpcomingKind.payday => LucideIcons.calendarClock,
          UpcomingKind.association => LucideIcons.users,
          UpcomingKind.certificateReturn => LucideIcons.scrollText,
        },
        background: item.kind == UpcomingKind.payday ? p.brandSoft : p.neutralSoft,
        foreground: item.kind == UpcomingKind.payday ? p.brandText : p.textMuted,
      ),
      title: switch (item.kind) {
        UpcomingKind.payday => context.t('القبض القادم'),
        UpcomingKind.association => item.title,
        UpcomingKind.certificateReturn => context.t('عائد شهادة {0}', [item.title]),
      },
      badge: switch (item.kind) {
        UpcomingKind.association => DotBadge(
            label: context.t(item.paid == true ? 'مدفوع' : (item.partial ? 'مدفوع جزئياً' : 'مستحق')),
            background: item.paid == true ? p.incomeSoft : (item.partial ? p.brandSoft : p.warningSoft),
            foreground: item.paid == true ? p.income : (item.partial ? p.brandText : p.warning),
            height: 22,
            fontSize: 11,
          ),
        UpcomingKind.certificateReturn when item.overdue > 0 => DotBadge(label: context.t('{0} متأخر', [item.overdue]), background: p.warningSoft, foreground: p.warning, height: 22, fontSize: 11),
        _ => null,
      },
      subtitle: Text.rich(
        TextSpan(children: [
          if (item.kind == UpcomingKind.association) TextSpan(text: '${context.t('القسط')} ${item.installmentNumber} · '),
          TextSpan(text: context.shortDate(item.date)),
          if (item.daysUntil >= 0) ...[
            const TextSpan(text: ' · '),
            TextSpan(text: item.daysUntil == 0 ? context.t('اليوم') : context.t('بعد {0} يوم', [item.daysUntil]), style: soon ? TextStyle(color: p.warning, fontWeight: FontWeight.w700) : null),
          ],
          if (item.kind == UpcomingKind.payday && item.amount != null) TextSpan(text: context.t(' · المتبقي بعد الخصومات')),
        ]),
        maxLines: 2,
      ),
      // Signed, so the direction never rests on colour alone: money coming in (+), an installment going out (−).
      trailing: item.amount == null
          ? Text(context.t('لا يوجد مبلغ متوقع'), style: TextStyle(fontSize: 11.5, color: p.textFaint))
          : MoneyText(
        item.kind == UpcomingKind.association ? -item.amount! : item.amount!,
        signed: true,
        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: item.kind == UpcomingKind.association ? p.text : p.income),
      ),
    );
  }
}

/// «تنبيهات الميزانية»: the month's spending against budget, then each category at 80% or more (web BudgetCard).
class BudgetAlertsCard extends StatelessWidget {
  const BudgetAlertsCard({super.key, required this.summary, required this.alerts});

  final BudgetSummary summary;
  final List<BudgetAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Without a budget there is nothing to compare against: only the alerts part (as the web).
          if (summary.budgetedCount > 0) ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          Text(context.t('الصرف'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                          MoneyText(summary.totalActual, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
                          Text(context.t('من'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                          MoneyText(summary.totalBudget, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                        ],
                      ),
                    ),
                    _statusBadge(context, summary.status),
                    const SizedBox(width: 8),
                    Text('${summary.usagePercent ?? '0'}%', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textStrong)),
                  ],
                ),
                const SizedBox(height: 10),
                // Bar widths read the API's percentage string — presentation only.
                UsageBar(fraction: double.parse(summary.usagePercent ?? '0') / 100, color: _statusColor(context, summary.status)),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          ],
          if (alerts.isEmpty)
            _EmptyBody(icon: LucideIcons.circleCheck, title: context.t('لا توجد تنبيهات'), description: context.t('كل التصنيفات أقل من 80% من ميزانيتها.'))
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (var i = 0; i < alerts.length; i++) ...[
                    if (i > 0) const SizedBox(height: 18),
                    _alertRow(context, alerts[i], i),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _alertRow(BuildContext context, BudgetAlert a, int index) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(a.colorHex), shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text))),
            _statusBadge(context, a.status),
          ],
        ),
        const SizedBox(height: 8),
        UsageBar(fraction: double.parse(a.usagePercent) / 100, color: _statusColor(context, a.status), delay: Duration(milliseconds: 120 * (index + 1))),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MoneyText(a.actual, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            Text(context.t('من'), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            MoneyText(a.budget, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            Text('·', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            Text('${a.usagePercent}%', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textMuted)),
          ],
        ),
      ],
    );
  }

  Color _statusColor(BuildContext context, BudgetStatus s) => switch (s) {
        BudgetStatus.overBudget => MallyColors.rose500,
        BudgetStatus.nearLimit => MallyColors.amber500,
        BudgetStatus.normal => context.palette.isDark ? MallyColors.brand400 : MallyColors.brand600,
      };

  Widget _statusBadge(BuildContext context, BudgetStatus s) {
    final p = context.palette;
    return switch (s) {
      BudgetStatus.overBudget => DotBadge(label: context.t('تجاوز الميزانية'), background: p.expenseSoft, foreground: p.expense),
      BudgetStatus.nearLimit => DotBadge(label: context.t('قريب من الحد'), background: p.warningSoft, foreground: p.warning),
      BudgetStatus.normal => const SizedBox.shrink(),
    };
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => GlassSurface(child: _EmptyBody(icon: icon, title: title));
}

class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.icon, required this.title, this.description});

  final IconData icon;
  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      child: Column(
        children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: p.incomeSoft, borderRadius: BorderRadius.circular(13)), child: Icon(icon, size: 20, color: p.income)),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
          if (description != null) ...[const SizedBox(height: 2), Text(description!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.textMuted))],
        ],
      ),
    );
  }
}
