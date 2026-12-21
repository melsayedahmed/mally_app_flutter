import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/palette.dart';
import '../../../data/transactions/transaction_models.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../ui/widgets/surfaces.dart';
import '../transactions_controller.dart';
import '../../wallets/instruments.dart' show instrumentLine;

/// The icon of a movement's class (web CLASS_ICON).
IconData classIcon(MovementClass c) => switch (c) {
      MovementClass.income => LucideIcons.trendingUp,
      MovementClass.expense => LucideIcons.receipt,
      MovementClass.transfer => LucideIcons.arrowLeftRight,
      MovementClass.receivable => LucideIcons.handCoins,
      MovementClass.liability => LucideIcons.landmark,
      MovementClass.investment => LucideIcons.gem,
      MovementClass.savings => LucideIcons.piggyBank,
      MovementClass.adjustment => LucideIcons.gitMerge,
      MovementClass.other => LucideIcons.circleDashed,
    };

/// The tinted icon tile of a movement: green for income, rose for expenses, neutral for the rest.
class MovementIcon extends StatelessWidget {
  const MovementIcon({super.key, required this.kind, this.size = 40});

  final MovementKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (kind.movementClass) {
      MovementClass.income => (p.incomeSoft, p.income),
      MovementClass.expense => (p.expenseSoft, p.expense),
      _ => (p.neutralSoft, p.textMuted),
    };
    return IconTile(icon: classIcon(kind.movementClass), background: bg, foreground: fg, size: size, iconSize: size * 0.48, radius: size * 0.32);
  }
}

/// One line of «العمليات» (web ItemRow): what it is, where and why, its tags,
/// a fee line when there is one, and the signed amount — + in green, − plain.
class TxRow extends StatelessWidget {
  const TxRow({super.key, required this.item, required this.onTap});

  final TxListItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = this.item;
    final (title, meta, tags, extra, locked) = switch (item) {
      RecordItem(:final record) => (_recordTitle(context, record), _meta(context, record.walletName, record.currency, record.notes ?? record.description, instrument: instrumentLine(context, record.instrumentName)), record.tags, _recordExtra(context, record), record.linkedTo != null),
      MovementItem(:final movement) => (_movementTitle(context, movement), _meta(context, movement.walletName, movement.currency, null), const <TagRef>[], _movementExtra(context, movement), false),
    };
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              MovementIcon(kind: item.kind),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(child: title),
                        if (locked) ...[
                          const SizedBox(width: 5),
                          Semantics(label: context.t('مرتبط بوحدة أخرى'), child: Icon(LucideIcons.lock, size: 13, color: p.textFaint)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    meta,
                    if (tags.isNotEmpty) ...[const SizedBox(height: 6), TagList(tags: tags, max: 2)],
                    if (extra != null) ...[const SizedBox(height: 4), extra],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              MoneyText(
                item.signedAmount,
                // A kind this build doesn't know: its direction is unknown here, so no sign.
                signed: item.kind != MovementKind.unknown,
                currency: item.currency,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: item.inflow ? p.income : p.text),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static TextStyle _titleStyle(MallyPalette p) => TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text);

  /// The category (with its colour) or the income source.
  Widget _recordTitle(BuildContext context, TxRecord r) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (r.refColor != null) ...[ColorDot(color: Color(r.refColor!)), const SizedBox(width: 6)],
        Flexible(child: Text(r.refLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: _titleStyle(p))),
      ],
    );
  }

  /// «تحويل صادر · سحب للمصاريف».
  Widget _movementTitle(BuildContext context, LedgerMovement m) {
    final p = context.palette;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: context.t(m.kind.label)),
        if (m.description != null) TextSpan(text: ' · ${m.description}', style: TextStyle(fontWeight: FontWeight.w400, color: p.textMuted)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _titleStyle(p),
    );
  }

  /// «البنك · ملاحظة» — the currency only when it isn't the account's.
  /// The wallet, its currency when not the account's, the instrument it was made with (when one), and the note.
  Widget _meta(BuildContext context, String wallet, String currency, String? note, {String? instrument}) {
    final p = context.palette;
    return Text(
      [wallet, if (currency != 'EGP') currency, ?instrument, ?note].join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, height: 1.4, color: p.textMuted),
    );
  }

  Widget? _recordExtra(BuildContext context, TxRecord r) {
    final p = context.palette;
    if (r.hasFee) {
      return FeeLine(color: p.warning, parts: [context.t('+ رسوم'), r.feeAmount!, context.t('· الخصم'), r.amount + r.feeAmount!], currency: r.currency);
    }
    if (r.linkedTo == TxLink.expenseFee && r.parentAmount != null) {
      return FeeLine(color: p.textMuted, parts: [context.t('رسوم على مصروف'), r.parentAmount!], currency: r.currency);
    }
    if (r.transferAmount != null) {
      return FeeLine(
        color: p.textMuted,
        parts: r.outgoingTotal != null ? [context.t('تحويل'), r.transferAmount!, context.t('+ رسوم'), r.amount] : [context.t('رسوم من تحويل'), r.transferAmount!],
        currency: r.currency,
      );
    }
    return null;
  }

  Widget? _movementExtra(BuildContext context, LedgerMovement m) {
    final p = context.palette;
    if (m.kind == MovementKind.expense && m.expenseFee != null) {
      return FeeLine(color: p.warning, parts: [context.t('+ رسوم'), m.expenseFee!, context.t('· إجمالي الخصم'), m.amount + m.expenseFee!], currency: m.currency);
    }
    if (m.kind == MovementKind.transferOut && m.transferFee != null && m.transferFeePayer == FeePayer.source) {
      return FeeLine(color: p.warning, parts: [context.t('+ رسوم'), m.transferFee!, context.t('· إجمالي الخارج'), m.amount + m.transferFee!], currency: m.currency);
    }
    return null;
  }
}

/// A small line of words and amounts: «+ رسوم 5.00 ج.م · الخصم 645.25 ج.م».
class FeeLine extends StatelessWidget {
  const FeeLine({super.key, required this.parts, required this.color, required this.currency});

  /// Strings and [Money] amounts, in reading order.
  final List<Object> parts;
  final Color color;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 11, height: 1.4, color: color);
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [for (final part in parts) part is Money ? MoneyText(part, currency: currency, style: style.copyWith(fontWeight: FontWeight.w700)) : Text('$part', style: style)],
    );
  }
}

class ColorDot extends StatelessWidget {
  const ColorDot({super.key, required this.color, this.size = 9});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle)));
}

/// The dot colour of a tag (web TAG_STYLE, the 500 shade).
Color tagDot(TagColor c) => switch (c) {
      TagColor.slate => const Color(0xFF64748B),
      TagColor.red => const Color(0xFFEF4444),
      TagColor.orange => const Color(0xFFF97316),
      TagColor.amber => const Color(0xFFF59E0B),
      TagColor.green => const Color(0xFF22C55E),
      TagColor.teal => const Color(0xFF14B8A6),
      TagColor.blue => const Color(0xFF3B82F6),
      TagColor.violet => const Color(0xFF8B5CF6),
      TagColor.pink => const Color(0xFFEC4899),
    };

/// A record's tags as small tinted pills, at most [max], then «+n».
class TagList extends StatelessWidget {
  const TagList({super.key, required this.tags, this.max = 10});

  final List<TagRef> tags;
  final int max;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shown = tags.take(max).toList();
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final tag in shown) TagPill(tag: tag),
        if (tags.length > shown.length)
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(11)),
            child: Text('+${tags.length - shown.length}', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.textMuted)),
          ),
      ],
    );
  }
}

class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.tag});

  final TagRef tag;

  @override
  Widget build(BuildContext context) {
    final dark = context.palette.isDark;
    final dot = tagDot(tag.color);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: dot.withValues(alpha: dark ? 0.16 : 0.1), borderRadius: BorderRadius.circular(11)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ColorDot(color: dot, size: 6),
          const SizedBox(width: 5),
          Text(tag.name, style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w700, color: Color.lerp(dot, dark ? Colors.white : Colors.black, dark ? 0.55 : 0.35))),
        ],
      ),
    );
  }
}

/// «اليوم · 5 ديسمبر» with the day's count at the end.
class DayHeading extends StatelessWidget {
  const DayHeading({super.key, required this.date, required this.count, required this.now});

  final DateTime date;
  final int count;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.palette.textMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(context.dayHeading(date, now), style: style))),
          Text(context.t('{0} عملية', [context.count(count)]), style: style.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
