import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../planning/common.dart';

// Shared pieces of the P4 (wealth & investments) and P5 (intelligence) screens.

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Pushes a page.
Future<void> pushPage(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Opens a form (the confirmation snackbar is never left over its save button) and confirms what it saved.
Future<void> openForm(BuildContext context, Widget form) async {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  final done = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
  if (done != null && context.mounted) showDone(context, done);
}

/// Runs a one-tap action (reverse, receive, archive…): refreshes everything on success, says why on failure.
Future<bool> runAction(BuildContext context, Future<void> Function() call, String done) async {
  final repos = Repos.of(context);
  try {
    await call();
    repos.changed();
    if (context.mounted) showDone(context, context.t(done));
    return true;
  } on WriteFailure catch (e) {
    if (context.mounted) showProblem(context, context.t(e.message));
    return false;
  }
}

/// A typed amount: positive, at most two decimals (the API checks it again).
bool amountOk(String text, {bool allowZero = false}) {
  final t = text.trim();
  if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(t)) return false;
  final m = Money.parse(t);
  return allowZero ? !m.isNegative : m.isPositive;
}

/// A quantity or a price with up to [decimals] decimals (shares: 4; grams: 3).
bool decimalOk(String text, {int decimals = 4}) {
  final t = text.trim();
  if (!RegExp('^\\d{1,12}(\\.\\d{1,$decimals})?\$').hasMatch(t)) return false;
  return Money.parse(t).isPositive;
}

/// The state every P4/P5 form shares: errors, the save button's phase, leaving with unsaved changes.
mixin FormStateKit<T extends StatefulWidget> on State<T> {
  Map<String, String> errors = const {};
  String? formError;
  ButtonPhase phase = ButtonPhase.idle;
  bool dirty = false;

  void touch() => setState(() {
        dirty = true;
        errors = const {};
        formError = null;
      });

  String? err(String k) => errors[k] == null ? null : context.t(errors[k]!);

  bool invalid(Map<String, String> found) {
    if (found.isEmpty) return false;
    HapticFeedback.mediumImpact();
    setState(() => errors = found);
    return true;
  }

  /// Saves through [call]; on success refreshes every screen and closes with [done] (Arabic source, translated here).
  Future<void> submit(Future<void> Function() call, String done) async {
    if (phase != ButtonPhase.idle) return;
    setState(() => phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final message = context.t(done);
    try {
      await call();
      repos.changed();
      if (!mounted) return;
      setState(() => phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(message);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }
}

/// The wallets money can move in (active, not credit cards, the account's currency).
Future<List<Wallet>> movableWallets(BuildContext context) async {
  final list = await Repos.of(context).wallets.list();
  return [for (final w in list) if (w.isActive && !w.isCreditCard) w];
}

/// A wallet, or none («بدون محفظة» when [noneLabel] is given).
class WalletChoice extends StatelessWidget {
  const WalletChoice({super.key, required this.label, required this.wallets, required this.value, required this.onChanged, this.noneLabel, this.error});

  final String label;
  final List<Wallet>? wallets;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String? noneLabel;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final list = wallets;
    if (list == null) return Text(context.t('جارٍ التحميل…'), style: TextStyle(color: context.palette.textMuted));
    return ChoiceGroup(label: label, error: error, children: [
      if (noneLabel != null) ChoicePill(label: context.t(noneLabel!), selected: value == null, onTap: () => onChanged(null)),
      for (final w in list) ChoicePill(label: w.name, icon: LucideIcons.wallet, selected: value == w.id, onTap: () => onChanged(w.id)),
    ]);
  }
}

/// A signed percentage («+12.50%» / «−3.20%») coloured by its sign; «—» without one.
class PercentText extends StatelessWidget {
  const PercentText(this.value, {super.key, this.style, this.invert = false});

  final String? value;
  final TextStyle? style;

  /// For figures where up is bad (spending).
  final bool invert;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = value;
    if (v == null) return Text('—', style: style);
    final negative = v.startsWith('-');
    final zero = RegExp(r'^-?0+(\.0+)?$').hasMatch(v);
    final good = invert ? negative : !negative;
    final color = zero ? p.textMuted : (good ? p.income : p.expense);
    return Text(zero ? '$v%' : (negative ? '−${v.substring(1)}%' : '+$v%'), textDirection: TextDirection.ltr, style: (style ?? const TextStyle()).copyWith(color: color, fontWeight: FontWeight.w700));
  }
}

/// A small «label: value» pair inside a card.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textMuted))),
        DefaultTextStyle.merge(style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textStrong), child: value),
      ]),
    );
  }
}

/// One series over time (net worth, a price, a forecast balance): a 2-px line, a quiet grid with its
/// lowest, middle and highest values, a zero line when it crosses zero, and the exact point under the
/// finger (or the last one) with its date and value. Geometry only uses doubles — every figure shown
/// is the exact [Money] / text it was given.
class LineChart extends StatefulWidget {
  const LineChart({super.key, required this.points, required this.format, required this.dateLabel, this.height = 180, this.markers = const {}, this.semanticsLabel});

  final List<({DateTime x, Money y})> points;
  final String Function(Money v) format;
  final String Function(DateTime d) dateLabel;
  final double height;

  /// Indexes of points to mark (a trade, a shortfall day).
  final Set<int> markers;
  final String? semanticsLabel;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _selected;

  int _nearest(double dx, double width) {
    final n = widget.points.length;
    if (n < 2) return 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    var f = (dx / width).clamp(0.0, 1.0);
    if (rtl) f = 1 - f;
    return (f * (n - 1)).round();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pts = widget.points;
    if (pts.isEmpty) return SizedBox(height: widget.height);
    final index = (_selected ?? pts.length - 1).clamp(0, pts.length - 1);
    final sel = pts[index];
    final values = [for (final q in pts) q.y];
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: widget.semanticsLabel ?? '${widget.dateLabel(pts.first.x)} ${widget.format(pts.first.y)} — ${widget.dateLabel(pts.last.x)} ${widget.format(pts.last.y)}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(widget.dateLabel(sel.x), style: TextStyle(fontSize: 12, color: p.textMuted))),
          Text(widget.format(sel.y), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
        ]),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, c) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => setState(() => _selected = _nearest(d.localPosition.dx, c.maxWidth)),
            onHorizontalDragUpdate: (d) => setState(() => _selected = _nearest(d.localPosition.dx, c.maxWidth)),
            child: ExcludeSemantics(
              child: CustomPaint(
                size: Size(c.maxWidth, widget.height),
                painter: _LinePainter(
                  values: [for (final v in values) v.shareOf(Money.parse('1'))],
                  selected: index,
                  markers: widget.markers,
                  rtl: rtl,
                  line: p.brandText,
                  grid: p.isDark ? const Color(0x1FFFFFFF) : const Color(0x1A000000),
                  zero: p.textFaint,
                  marker: p.warning,
                  surface: p.isDark ? const Color(0xFF14171C) : Colors.white,
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 4),
        Row(children: [
          Text(widget.format(min), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10.5, color: p.textFaint)),
          const Spacer(),
          Text(widget.format(max), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10.5, color: p.textFaint)),
        ]),
      ]),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.selected, required this.markers, required this.rtl, required this.line, required this.grid, required this.zero, required this.marker, required this.surface});

  final List<double> values;
  final int selected;
  final Set<int> markers;
  final bool rtl;
  final Color line;
  final Color grid;
  final Color zero;
  final Color marker;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).abs() < 1e-9 ? 1.0 : hi - lo;
    const pad = 6.0;
    final h = size.height - pad * 2;
    double x(int i) {
      final f = values.length < 2 ? 0.5 : i / (values.length - 1);
      return (rtl ? 1 - f : f) * size.width;
    }

    double y(double v) => pad + h - (v - lo) / span * h;
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      canvas.drawLine(Offset(0, pad + h * f), Offset(size.width, pad + h * f), g);
    }
    if (lo < 0 && hi > 0) {
      final zy = y(0);
      final z = Paint()
        ..color = zero
        ..strokeWidth = 1;
      for (var dx = 0.0; dx < size.width; dx += 8) {
        canvas.drawLine(Offset(dx, zy), Offset(dx + 4, zy), z);
      }
    }
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final o = Offset(x(i), y(values[i]));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (final m in markers) {
      if (m < 0 || m >= values.length) continue;
      canvas.drawCircle(Offset(x(m), y(values[m])), 4, Paint()..color = marker);
    }
    final s = Offset(x(selected), y(values[selected]));
    canvas.drawLine(Offset(s.dx, pad), Offset(s.dx, size.height - pad), Paint()..color = grid..strokeWidth = 1);
    canvas.drawCircle(s, 6, Paint()..color = surface);
    canvas.drawCircle(s, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.values != values || old.selected != selected || old.line != line || old.rtl != rtl;
}

/// A simple empty state inside a page.
class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.icon, required this.title, this.text, this.action});

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurfaceBox(
      child: Column(children: [
        Icon(icon, size: 30, color: p.textFaint),
        const SizedBox(height: 10),
        Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
        if (text != null) ...[const SizedBox(height: 4), Text(text!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted))],
        if (action != null) ...[const SizedBox(height: 12), action!],
      ]),
    );
  }
}

/// A padded surface (the glass card) for free content.
class GlassSurfaceBox extends StatelessWidget {
  const GlassSurfaceBox({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => FigureCard(children: [Padding(padding: padding, child: child)]);
}

/// An amount as text («12,500.00 ج.م» / «EGP 12,500.00»), masked when the user hides amounts.
String moneyLabel(BuildContext context, Money m, {bool signed = false, String currency = 'EGP'}) {
  final hidden = SettingsScope.of(context).amountsHidden.value;
  final digits = m.formatAbs();
  final sign = m.isNegative ? '−' : (signed && m.isPositive ? '+' : '');
  final figure = hidden ? '•' * digits.replaceAll(',', '').length.clamp(4, 9) : '$sign$digits';
  final label = currency == 'EGP' ? context.t('ج.م') : currency;
  return Directionality.of(context) == TextDirection.rtl ? '$figure $label' : '$label $figure';
}
