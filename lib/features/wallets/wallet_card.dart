import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/more/more_repositories.dart' show WalletTrend;
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/money_text.dart';

// A wallet as on the web's «المحافظ» (MobileWallets WalletCard + MiniTrend):
// its colour stripe, type icon, name, savings mark and status, the balance
// (a card shows what is owed), the opening balance and the last 30 days.

IconData walletTypeIcon(WalletType t) => switch (t) {
      WalletType.cash => LucideIcons.banknote,
      WalletType.bank => LucideIcons.landmark,
      WalletType.eWallet => LucideIcons.smartphone,
      WalletType.card => LucideIcons.creditCard,
      WalletType.other => LucideIcons.wallet,
    };

class WalletCard extends StatelessWidget {
  const WalletCard({super.key, required this.wallet, required this.trend, required this.trendsLoading, required this.onTap, this.trailing, this.instruments = const []});

  final Wallet wallet;
  final WalletTrend? trend;
  final bool trendsLoading;
  final VoidCallback onTap;

  /// Replaces the chevron (the reorder arrows).
  final Widget? trailing;

  /// The cards and apps that reach this wallet's money (its active payment methods' labels), shown under the
  /// balance so a payment method is seen where its wallet is; the balance is the wallet's alone.
  final List<String> instruments;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = wallet;
    final color = Color(w.color);
    final owed = w.isCreditCard && w.balance.isNegative;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Pressable(
      onTap: trailing == null ? onTap : null,
      scale: 0.985,
      child: Opacity(
        opacity: w.status == 'archived' ? 0.6 : 1,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.cardBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.isDark ? 0.25 : 0.05), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 4, color: color),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: (p.isDark ? Colors.white : Colors.black).withValues(alpha: 0.06))),
                    child: Icon(walletTypeIcon(w.type), size: 20, color: p.isDark ? Color.lerp(color, Colors.white, 0.35) : color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
                        if (w.isSavings) ...[const SizedBox(width: 6), _Chip(icon: LucideIcons.piggyBank, label: context.t('ادخار'), bg: p.brandSoft, fg: p.brandText)],
                        if (w.status != 'active') ...[const SizedBox(width: 6), _Chip(label: context.t(w.status == 'archived' ? 'مؤرشفة' : 'غير نشطة'), bg: p.neutralSoft, fg: p.textMuted)],
                      ]),
                      const SizedBox(height: 2),
                      Row(children: [
                        Text(context.t(w.type.label), style: TextStyle(fontSize: 12, color: p.textMuted)),
                        if (w.currency != 'EGP') ...[const SizedBox(width: 6), _Chip(label: w.currency, bg: p.neutralSoft, fg: p.textMuted)],
                      ]),
                    ]),
                  ),
                  trailing ?? Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, size: 18, color: p.textFaint),
                ]),
                const SizedBox(height: 12),
                if (w.isCreditCard) Text(context.t(owed ? 'المبلغ المستحق' : 'لا يوجد مستحق'), style: TextStyle(fontSize: 12, color: p.textMuted)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: MoneyText(
                    owed ? -w.balance : w.balance,
                    currency: w.currency,
                    style: TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w900, letterSpacing: -0.4, color: owed ? p.cardDebt : (w.balance.isNegative ? p.expense : p.textStrong)),
                  ),
                ),
                const SizedBox(height: 2),
                Row(children: [
                  Text('${context.t('افتتاحي')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
                  MoneyText(w.openingBalance, currency: w.currency, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
                if (instruments.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Semantics(
                    label: '${context.t('وسائل الدفع')}: ${instruments.join('، ')}',
                    excludeSemantics: true,
                    child: Row(children: [
                      Icon(LucideIcons.creditCard, size: 13, color: p.textMuted),
                      const SizedBox(width: 4),
                      Expanded(child: Text(instruments.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted))),
                    ]),
                  ),
                ],
                const SizedBox(height: 6),
                Divider(height: 1, thickness: 1, color: p.divider),
                const SizedBox(height: 6),
                MiniTrend(trend: trend, loading: trendsLoading),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.bg, required this.fg, this.icon});

  final String label;
  final Color bg;
  final Color fg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 11, color: fg), const SizedBox(width: 3)],
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
        ]),
      );
}

/// «+6.25%», «−6.25%», «0.00%», «<0.01%»; null without a meaningful percentage (web trendPercentText).
String? trendPercentText(WalletTrend t) {
  final pct = t.percent;
  final dir = t.direction;
  if (pct == null || dir == null) return null;
  if (dir == 'flat') return '0.00%';
  final size = pct.replaceFirst('-', '');
  final shown = Money.parse(size).isZero ? '<0.01%' : '$size%';
  return '${dir == 'up' ? '+' : '−'}$shown';
}

/// The last 30 days as a small line with a light fill, the change and the period.
/// Rising green with an up arrow and «+», falling red with «−», flat neutral — never colour alone.
class MiniTrend extends StatelessWidget {
  const MiniTrend({super.key, required this.trend, required this.loading, this.height = 28});

  final WalletTrend? trend;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = trend;
    if (loading) return SizedBox(height: height, child: Center(child: LinearProgressIndicator(minHeight: 2, color: p.textFaint, backgroundColor: p.neutralSoft)));
    if (t == null || t.coverage == 'unavailable' || t.direction == null || t.points.length < 2) {
      return SizedBox(height: height, child: Align(alignment: AlignmentDirectional.centerStart, child: Text(context.t('لا يتوفر سجل كافٍ لعرض اتجاه الرصيد.'), style: TextStyle(fontSize: 11.5, color: p.textFaint))));
    }
    final (color, icon) = switch (t.direction) {
      'up' => (p.income, LucideIcons.arrowUpRight),
      'down' => (p.expense, LucideIcons.arrowDownRight),
      _ => (MallyColors.slate400, LucideIcons.minus),
    };
    final pct = trendPercentText(t);
    final period = t.coverage == 'partial' ? context.t('منذ {0}', [context.shortDate(DateTime.parse(t.points.first.date))]) : context.t('آخر {0} يومًا', [t.days]);
    return SizedBox(
      height: height,
      child: Row(children: [
        Expanded(child: CustomPaint(painter: _Sparkline(values: [for (final x in t.points) x.balance], color: color), child: const SizedBox.expand())),
        const SizedBox(width: 10),
        Icon(icon, size: 14, color: color),
        if (pct != null) Text(pct, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(width: 6),
        Text(period, style: TextStyle(fontSize: 11, color: p.textMuted)),
      ]),
    );
  }
}

class _Sparkline extends CustomPainter {
  _Sparkline({required this.values, required this.color});

  final List<Money> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Pixels only: the balances become screen coordinates here, never a figure shown or added.
    final ys = [for (final v in values) v.value.toDouble()];
    final lo = ys.reduce((a, b) => a < b ? a : b);
    final hi = ys.reduce((a, b) => a > b ? a : b);
    final span = hi - lo;
    const pad = 2.0;
    double x(int i) => i / (ys.length - 1) * size.width;
    double y(double v) => span == 0 ? size.height / 2 : pad + (1 - (v - lo) / span) * (size.height - 2 * pad);
    final line = Path()..moveTo(x(0), y(ys[0]));
    for (var i = 1; i < ys.length; i++) {
      line.lineTo(x(i), y(ys[i]));
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Sparkline old) => old.values != values || old.color != color;
}
