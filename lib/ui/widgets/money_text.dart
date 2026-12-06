import 'package:material_ui/material_ui.dart';

import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/motion/motion.dart';
import '../../core/settings/app_settings.dart';

/// An amount the web's way (MoneyText): the figure is always LTR with
/// tabular Latin digits, the currency follows lighter and smaller («ج.م» in
/// Arabic, the code in English), "−" for negatives and "+" when [signed].
/// Privacy mode masks the figure (and hides it from screen readers); only
/// amounts rebuild when it toggles.
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.style, this.signed = false, this.color, this.currency = 'EGP'});

  final Money amount;
  final TextStyle? style;
  final bool signed;
  final Color? color;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final hidden = SettingsScope.of(context).amountsHidden;
    return ValueListenableBuilder<bool>(
      valueListenable: hidden,
      builder: (context, isHidden, _) => _MoneyFigure(amount: amount, style: style, signed: signed, color: color, currency: currency, hidden: isHidden),
    );
  }
}

/// A figure that counts up from zero through exact two-decimal steps
/// (piasters) when it first appears — the final frame is always the exact
/// amount. Later changes (a refresh, another month) show the new amount at
/// once: a figure that re-counts on every update reads as noise. [countUp]
/// false shows it at once from the start; reduced motion and privacy skip it too.
class AnimatedMoneyText extends StatefulWidget {
  const AnimatedMoneyText(this.amount, {super.key, this.style, this.signed = false, this.color, this.currency = 'EGP', this.duration = Motion.value, this.countUp = true});

  final Money amount;
  final TextStyle? style;
  final bool signed;
  final Color? color;
  final String currency;
  final Duration duration;
  final bool countUp;

  @override
  State<AnimatedMoneyText> createState() => _AnimatedMoneyTextState();
}

class _AnimatedMoneyTextState extends State<AnimatedMoneyText> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);
  late final CurvedAnimation _curve = CurvedAnimation(parent: _controller, curve: Motion.settle);
  bool _first = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_first) {
      _first = false;
      if (!widget.countUp || context.reduceMotion || SettingsScope.of(context).amountsHidden.value) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void didUpdateWidget(AnimatedMoneyText old) {
    super.didUpdateWidget(old);
    if (old.amount != widget.amount) _controller.value = 1;
  }

  Money _current() {
    if (_controller.value >= 1) return widget.amount;
    return Money.fromPiasters((widget.amount.piasters * _curve.value).round());
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = SettingsScope.of(context).amountsHidden;
    return RepaintBoundary(
      child: ValueListenableBuilder<bool>(
        valueListenable: hidden,
        builder: (context, isHidden, _) => AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _MoneyFigure(amount: _current(), style: widget.style, signed: widget.signed, color: widget.color, currency: widget.currency, hidden: isHidden),
        ),
      ),
    );
  }
}

class _MoneyFigure extends StatelessWidget {
  const _MoneyFigure({required this.amount, required this.style, required this.signed, required this.color, required this.currency, required this.hidden});

  final Money amount;
  final TextStyle? style;
  final bool signed;
  final Color? color;
  final String currency;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style).copyWith(color: color ?? style?.color);
    final label = currency == 'EGP' ? context.t('ج.م') : currency;
    final sign = amount.isNegative ? '−' : (signed && amount.isPositive ? '+' : '');
    final digits = amount.formatAbs();
    // Privacy: a mask of the figure's own length, so the layout doesn't jump.
    final figure = hidden ? '•' * digits.replaceAll(',', '').length.clamp(4, 9) : '$sign$digits';
    final numberStyle = base.copyWith(fontFeatures: const [FontFeature.tabularFigures()], letterSpacing: hidden ? 1.5 : base.letterSpacing);
    Widget number = Text(figure, textDirection: TextDirection.ltr, maxLines: 1, softWrap: false, style: numberStyle);
    if (hidden) number = Semantics(label: context.t('إخفاء المبالغ'), child: ExcludeSemantics(child: number));
    final currencyLabel = Text(
      label,
      maxLines: 1,
      style: base.copyWith(fontSize: (base.fontSize ?? 14) * 0.72, fontWeight: FontWeight.w500, color: (base.color ?? Colors.black).withValues(alpha: 0.6), letterSpacing: 0),
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // RTL: «48,250.75 ج.م» (figure at the start); LTR: «EGP 48,250.75».
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: rtl ? [number, const SizedBox(width: 4), currencyLabel] : [currencyLabel, const SizedBox(width: 4), number],
    );
  }
}
