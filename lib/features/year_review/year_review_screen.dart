import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/motion/motion.dart';
import '../../data/year_review/year_review.dart';
import '../../ui/widgets/money_text.dart';
import '../quick_add/quick_add_sheet.dart';

/// «ملخص السنة»: the year told as a story — one animated screen after another, each on its own colour, with the
/// story bars on top. Tap the far side to go on, the near side to go back, hold to pause, swipe down to close.
/// Screens without figures (no investing, no net-worth history…) are left out.
class YearReviewScreen extends StatefulWidget {
  const YearReviewScreen({super.key, required this.year, required this.repo});

  final int year;
  final YearReviewRepository repo;

  @override
  State<YearReviewScreen> createState() => _YearReviewScreenState();
}

class _YearReviewScreenState extends State<YearReviewScreen> {
  late Future<YearReviewData> _load = widget.repo.review(widget.year);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF14110F),
        body: FutureBuilder<YearReviewData>(
          future: _load,
          builder: (context, snap) {
            if (snap.hasError) {
              return _Message(
                icon: LucideIcons.cloudOff,
                title: context.t('تعذر تحميل ملخص السنة'),
                action: context.t('إعادة المحاولة'),
                onAction: () => setState(() => _load = widget.repo.review(widget.year)),
              );
            }
            final data = snap.data;
            if (data == null) return const Center(child: CircularProgressIndicator(color: Colors.white));
            if (!data.ready) return _Locked(data: data);
            return _Story(data: data);
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- the story

typedef _SlideBuilder = Widget Function(BuildContext context, Animation<double> t);

class _Slide {
  const _Slide(this.colors, this.build);

  final List<Color> colors;
  final _SlideBuilder build;
}

class _Story extends StatefulWidget {
  const _Story({required this.data});

  final YearReviewData data;

  @override
  State<_Story> createState() => _StoryState();
}

class _StoryState extends State<_Story> with SingleTickerProviderStateMixin {
  static const _perSlide = Duration(milliseconds: 6500);
  late final AnimationController _progress = AnimationController(vsync: this, duration: _perSlide)..addStatusListener(_onStatus);
  late final List<_Slide> _slides = _buildSlides(widget.data);
  int _index = 0;
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    _progress.forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed && _index < _slides.length - 1) _go(1);
  }

  void _go(int step) {
    final next = _index + step;
    if (next < 0) {
      _progress.forward(from: 0);
      return;
    }
    if (next >= _slides.length) return;
    HapticFeedback.selectionClick();
    setState(() => _index = next);
    _progress.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    final reduce = context.reduceMotion;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) {
        final w = MediaQuery.sizeOf(context).width;
        // The near side (where reading starts) goes back; the rest goes on.
        final nearSide = rtl ? d.globalPosition.dx > w * 0.7 : d.globalPosition.dx < w * 0.3;
        _go(nearSide ? -1 : 1);
      },
      onLongPressStart: (_) => _progress.stop(),
      onLongPressEnd: (_) => _progress.forward(),
      onVerticalDragUpdate: (d) => setState(() => _drag = math.max(0, _drag + d.delta.dy)),
      onVerticalDragEnd: (d) {
        if (_drag > 120 || (d.primaryVelocity ?? 0) > 700) {
          Navigator.of(context).maybePop();
        } else {
          setState(() => _drag = 0);
        }
      },
      child: Transform.translate(
        offset: Offset(0, _drag),
        child: Transform.scale(
          scale: 1 - math.min(_drag, 300) / 3000,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_drag > 0 ? 28 : 0),
            child: AnimatedContainer(
              duration: context.motion(Motion.slow),
              curve: Curves.easeInOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: slide.colors),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(child: _Sparkles()),
                  SafeArea(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                          child: _Bars(count: _slides.length, index: _index, progress: _progress),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            tooltip: context.t('إغلاق'),
                            icon: const Icon(LucideIcons.x, color: Colors.white),
                          ),
                        ),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: context.motion(Motion.slow),
                            switchInCurve: Motion.settle,
                            transitionBuilder: (child, a) => FadeTransition(
                              opacity: a,
                              child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child),
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(_index),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                                // The slide fits the screen: scaled down on a short phone, never cut.
                                child: LayoutBuilder(
                                  builder: (context, box) => FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(width: box.maxWidth, child: slide.build(context, reduce ? kAlwaysCompleteAnimation : _progress)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.count, required this.index, required this.progress});

  final int count;
  final int index;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 3,
                child: AnimatedBuilder(
                  animation: progress,
                  builder: (_, _) => LinearProgressIndicator(
                    value: i < index ? 1 : (i == index ? progress.value : 0),
                    backgroundColor: Colors.white.withValues(alpha: 0.3),
                    valueColor: const AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- the screens

const _white = Colors.white;
TextStyle _h(double size, {FontWeight weight = FontWeight.w900, Color color = _white, double height = 1.25}) => TextStyle(fontSize: size, fontWeight: weight, color: color, height: height);
TextStyle get _muted => TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _white.withValues(alpha: 0.82), height: 1.5);

/// A piece that rises and fades in when the slide's clock passes [at] (0–1 of the slide's time).
Widget _rise(Animation<double> t, double at, Widget child, {double rise = 26, double span = 0.1}) {
  final a = CurvedAnimation(
    parent: t,
    curve: Interval(at, math.min(1, at + span), curve: Motion.settle),
  );
  return AnimatedBuilder(
    animation: a,
    child: child,
    builder: (_, child) => Opacity(
      opacity: a.value.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, rise * (1 - a.value)), child: child),
    ),
  );
}

/// A whole number counting up from zero while the slide's clock runs from [at].
class _Count extends StatelessWidget {
  const _Count(this.t, this.value, {this.at = 0.05, this.style});

  final Animation<double> t;
  final int value;
  final double at;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(
      parent: t,
      curve: Interval(at, math.min(1, at + 0.22), curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (context, _) => Text(context.count((value * a.value).round()), textDirection: TextDirection.ltr, style: style ?? _h(64)),
    );
  }
}

/// Shrinks a figure to the width when it doesn't fit.
Widget _fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);

String _month(BuildContext context, int year, int month) => context.monthLabel(year, month).split(' ').first;

String _pct(double v) => '${v.abs() < 10 ? v.toStringAsFixed(1) : v.round()}%';

List<_Slide> _buildSlides(YearReviewData d) {
  final hasIncome = d.income.isPositive;
  return [
    // 1 · the year
    _Slide(const [Color(0xFFE8480C), Color(0xFFFF8A1F)], (context, t) {
      final digits = '${d.year}'.split('');
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _rise(t, 0.0, Text(context.t('رحلتك في مالي'), style: _muted.copyWith(fontSize: 18))),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < digits.length; i++)
                    AnimatedBuilder(
                      animation: t,
                      builder: (_, _) {
                        final v = Interval(0.02 + i * 0.035, 0.18 + i * 0.035, curve: Curves.elasticOut).transform(t.value);
                        return Transform.translate(
                          offset: Offset(0, -140 * (1 - v)),
                          child: Opacity(
                            opacity: v.clamp(0, 1),
                            child: Text(digits[i], style: _h(104, height: 1)),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          _rise(
            t,
            0.25,
            Text(
              context.t('سنة كاملة من فلوسك… يلا نشوفها سوا'),
              textAlign: TextAlign.center,
              style: _h(22, weight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 40),
          _rise(t, 0.4, Text(context.t('اضغط علشان تكمل'), style: _muted.copyWith(fontSize: 13))),
        ],
      );
    }),

    // 2 · the year in numbers
    _Slide(const [Color(0xFF3B1E9A), Color(0xFF6D3BE6)], (context, t) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _rise(t, 0.0, Text(context.t('السنة دي سجّلت'), style: _h(26, weight: FontWeight.w700))),
          _Count(t, d.transactions, at: 0.05, style: _h(96, height: 1.1)),
          _rise(t, 0.12, Text(context.t('معاملة'), style: _h(28, weight: FontWeight.w700))),
          const SizedBox(height: 34),
          _rise(t, 0.3, _Stat(icon: '📅', value: context.count(d.activeDays), label: context.t('يوم كنت فيه ماسك فلوسك'))),
          const SizedBox(height: 12),
          _rise(t, 0.38, _Stat(icon: '🔥', value: context.count(d.bestStreak), label: context.t('يوم ورا بعض — أطول سلسلة ليك'))),
        ],
      );
    }),

    // 3 · in and out
    _Slide(const [Color(0xFF064E46), Color(0xFF0F9F8C)], (context, t) {
      final top = d.income > d.expenses ? d.income : d.expenses;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _rise(t, 0.0, Text(hasIncome ? context.t('دخل وطلع') : context.t('صرفت السنة دي'), style: _h(30))),
          const SizedBox(height: 26),
          SizedBox(
            height: 230,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (hasIncome)
                  Expanded(
                    child: _Bar(t: t, at: 0.06, share: d.income.shareOf(top), color: const Color(0xFF7CF5C9), label: context.t('دخل'), amount: d.income, currency: d.currency),
                  ),
                if (hasIncome) const SizedBox(width: 18),
                Expanded(
                  child: _Bar(t: t, at: 0.14, share: d.expenses.shareOf(top), color: const Color(0xFFFFB38A), label: context.t('مصروف'), amount: d.expenses, currency: d.currency),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          if (hasIncome) ...[
            _rise(t, 0.3, Text(d.saved.isNegative ? context.t('صرفت زيادة عن دخلك') : context.t('وفّرت'), style: _muted)),
            _rise(t, 0.32, _fit(AnimatedMoneyText(d.saved.abs(), currency: d.currency, style: _h(40)))),
            if (d.savingsRate != null) _rise(t, 0.4, Text(context.t('يعني {0} من دخلك', [_pct(d.savingsRate!)]), style: _muted)),
          ],
        ],
      );
    }),

    // 4 · where it went
    if (d.categories.isNotEmpty)
      _Slide(const [Color(0xFF7A1457), Color(0xFFD9467F)], (context, t) {
        final c = d.categories;
        // The podium: second, first, third — revealed third, second, first.
        final order = [if (c.length > 1) 1, 0, if (c.length > 2) 2];
        const heights = [190.0, 140.0, 105.0];
        const reveal = [0.34, 0.2, 0.08];
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _rise(t, 0.0, Text(context.t('فلوسك راحت فين؟'), style: _h(30))),
            const SizedBox(height: 8),
            _rise(t, 0.02, Text(context.t('أكتر 3 حاجات صرفت عليها'), style: _muted)),
            const SizedBox(height: 30),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final i in order)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: _rise(
                        t,
                        reveal[i],
                        rise: 80,
                        span: 0.12,
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(['🥇', '🥈', '🥉'][i], style: const TextStyle(fontSize: 34)),
                            const SizedBox(height: 4),
                            Text(
                              c[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _h(17, weight: FontWeight.w800),
                            ),
                            Text(_pct(c[i].share), style: _muted.copyWith(fontSize: 13)),
                            const SizedBox(height: 8),
                            Container(
                              height: heights[i],
                              decoration: BoxDecoration(
                                color: Color.lerp(c[i].color, Colors.white, 0.15),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                              ),
                              alignment: Alignment.topCenter,
                              padding: const EdgeInsets.only(top: 12),
                              child: Text('${i + 1}', style: _h(40)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            _rise(t, 0.45, Text(context.t('على {0} لوحده صرفت', [c.first.name]), style: _muted)),
            _rise(t, 0.47, _fit(MoneyText(c.first.amount, currency: d.currency, style: _h(30)))),
          ],
        );
      }),

    // 5 · the months
    if (d.topMonth != null)
      _Slide(const [Color(0xFF0B1E4B), Color(0xFF1D4ED8)], (context, t) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _rise(t, 0.0, Text(context.t('سنتك شهر بشهر'), style: _h(30))),
            const SizedBox(height: 30),
            SizedBox(
              height: 210,
              child: _MonthsChart(t: t, months: d.months, top: d.topMonth!.month, calm: d.calmMonth?.month),
            ),
            const SizedBox(height: 10),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final m in const [1, 4, 7, 10, 12]) Text(_month(context, d.year, m), style: _muted.copyWith(fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 28),
            _rise(t, 0.35, _Stat(icon: '📈', value: _month(context, d.year, d.topMonth!.month), label: context.t('أغلى شهر — صرفت فيه'), money: d.topMonth!.expenses, currency: d.currency)),
            if (d.calmMonth != null) ...[
              const SizedBox(height: 12),
              _rise(t, 0.43, _Stat(icon: '🧘', value: _month(context, d.year, d.calmMonth!.month), label: context.t('أهدى شهر — صرفت فيه بس'), money: d.calmMonth!.expenses, currency: d.currency)),
            ],
          ],
        );
      }),

    // 6 · the biggest day
    if (d.topDay != null)
      _Slide(const [Color(0xFF8A1C1C), Color(0xFFF0523D)], (context, t) {
        final day = d.topDay!;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _rise(t, 0.0, Text(context.t('اليوم اللي الفلوس طارت فيه'), textAlign: TextAlign.center, style: _h(28))),
            const SizedBox(height: 26),
            _Flip(
              t: t,
              at: 0.08,
              child: Container(
                width: 170,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 16))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: const Color(0xFFE11D48),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      child: Text(_month(context, d.year, day.date.month), style: _h(18)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text('${day.date.day}', style: _h(70, color: const Color(0xFF111827), height: 1.1)),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        context.weekday(day.date),
                        style: _h(15, weight: FontWeight.w700, color: const Color(0xFF6B7280)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 26),
            _rise(t, 0.3, Text(context.t('صرفت في يوم واحد'), style: _muted)),
            _rise(t, 0.32, _fit(AnimatedMoneyText(day.amount, currency: d.currency, style: _h(38)))),
            if (day.category != null) _rise(t, 0.38, Text(context.t('أغلبها على {0}', [day.category!]), style: _muted)),
            if (d.biggest != null) ...[
              const SizedBox(height: 22),
              _rise(
                t,
                0.5,
                _Glass(
                  child: Row(
                    children: [
                      const Text('🧾', style: TextStyle(fontSize: 26)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.t('أكبر مصروف في السنة'), style: _muted.copyWith(fontSize: 12.5)),
                            Text(
                              d.biggest!.description ?? d.biggest!.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _h(16, weight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      MoneyText(d.biggest!.amount, currency: d.currency, style: _h(17)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      }),

    // 7 · the persona
    _Slide(const [Color(0xFF8C5A00), Color(0xFFF2B705)], (context, t) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _rise(t, 0.0, Text(context.t('شخصيتك المالية في {0}', [d.year]), style: _h(24, weight: FontWeight.w800))),
          const SizedBox(height: 28),
          _Flip(
            t: t,
            at: 0.1,
            full: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 30, 22, 30),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1405),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFFFD45C), width: 2),
              ),
              child: Column(
                children: [
                  _Pulse(
                    t: t,
                    child: Text(d.persona.emoji, style: const TextStyle(fontSize: 84)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    d.persona.title,
                    textAlign: TextAlign.center,
                    style: _h(34, color: const Color(0xFFFFD45C)),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    d.persona.description,
                    textAlign: TextAlign.center,
                    style: _muted.copyWith(fontSize: 16.5, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }),

    // 8 · net worth
    if (d.netWorth != null)
      _Slide(const [Color(0xFF14532D), Color(0xFF22A35A)], (context, t) {
        final n = d.netWorth!;
        final up = !n.change.isNegative;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _rise(t, 0.0, Text(context.t('صافي ثروتك'), style: _h(30))),
            const SizedBox(height: 30),
            _rise(t, 0.06, Text(context.t('في {0}', [context.longDate(n.from)]), style: _muted)),
            _rise(
              t,
              0.08,
              _fit(MoneyText(n.fromValue, currency: d.currency, style: _h(28, weight: FontWeight.w700))),
            ),
            const SizedBox(height: 14),
            _rise(t, 0.18, Icon(LucideIcons.arrowDown, color: _white.withValues(alpha: 0.7), size: 30)),
            const SizedBox(height: 14),
            _rise(t, 0.26, Text(context.t('في {0}', [context.longDate(n.to)]), style: _muted)),
            _rise(t, 0.28, _fit(AnimatedMoneyText(n.toValue, currency: d.currency, style: _h(42)))),
            const SizedBox(height: 26),
            _rise(
              t,
              0.4,
              _Glass(
                child: Row(
                  children: [
                    Text(up ? '🚀' : '🌧️', style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(up ? context.t('زادت') : context.t('قلّت'), style: _h(18, weight: FontWeight.w800)),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoneyText(n.change, signed: true, currency: d.currency, style: _h(18)),
                        if (n.percent != null) Text(_pct(n.percent!), textDirection: TextDirection.ltr, style: _muted.copyWith(fontSize: 13)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),

    // 9 · investing
    if (d.investing != null)
      _Slide(const [Color(0xFF1F2937), Color(0xFF4B3A0E)], (context, t) {
        final i = d.investing!;
        final tiles = <Widget>[
          if (double.parse(i.gold) > 0) _Tile(emoji: '🪙', value: context.t('{0} جرام', [_grams(i.gold)]), label: context.t('دهب اشتريته')),
          if (double.parse(i.silver) > 0) _Tile(emoji: '🥈', value: context.t('{0} جرام', [_grams(i.silver)]), label: context.t('فضة اشتريتها')),
          if (i.stockBuys > 0) _Tile(emoji: '📊', value: context.count(i.stockBuys), label: context.t('عملية شرا أسهم')),
          if (i.dividends.isPositive) _Tile(emoji: '💵', money: i.dividends, currency: d.currency, label: context.t('توزيعات أرباح')),
          if (i.certificateReturns.isPositive) _Tile(emoji: '🏦', money: i.certificateReturns, currency: d.currency, label: context.t('عائد شهادات')),
        ];
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _rise(t, 0.0, Text(context.t('فلوسك اشتغلت كمان'), style: _h(30, color: const Color(0xFFFFD45C)))),
            const SizedBox(height: 8),
            _rise(t, 0.02, Text(context.t('استثماراتك السنة دي'), style: _muted)),
            const SizedBox(height: 26),
            for (var k = 0; k < tiles.length; k++) Padding(padding: const EdgeInsets.only(bottom: 12), child: _rise(t, 0.08 + k * 0.07, tiles[k])),
          ],
        );
      }),

    // 10 · progress
    _Slide(const [Color(0xFF0C4A6E), Color(0xFF0EA5E9)], (context, t) {
      final p = d.progress;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _rise(t, 0.0, Text(context.t('اتقدمت قد إيه؟'), style: _h(30))),
          const SizedBox(height: 26),
          _Pulse(
            t: t,
            child: Container(
              width: 150,
              height: 150,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFFFFE27A), Color(0xFFF59E0B)]),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.t('المستوى'),
                    style: _h(15, color: const Color(0xFF3B2600), weight: FontWeight.w700),
                  ),
                  Text('${p.level}', style: _h(60, color: const Color(0xFF3B2600), height: 1.05)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _rise(t, 0.15, Text(p.levelTitle, style: _h(22, weight: FontWeight.w800))),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _rise(t, 0.25, _Tile(emoji: '⚡', countT: t, count: p.xp, label: context.t('نقطة خبرة'))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _rise(t, 0.3, _Tile(emoji: '🏆', value: context.count(p.achievements), label: context.t('إنجاز فتحته'))),
              ),
            ],
          ),
          if (p.payouts > 0) ...[const SizedBox(height: 12), _rise(t, 0.36, _Tile(emoji: '🤝', value: context.count(p.payouts), label: context.t('مرة قبضت دورك في جمعية')))],
        ],
      );
    }),

    // 11 · «عم فلوس»
    _Slide(const [Color(0xFF3F2A14), Color(0xFF8B5E34)], (context, t) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _rise(t, 0.0, const Text('👴🏽', style: TextStyle(fontSize: 90))),
          const SizedBox(height: 8),
          _rise(t, 0.04, Text(context.t('عم فلوس بيقولك'), style: _h(22, weight: FontWeight.w800))),
          const SizedBox(height: 20),
          _rise(
            t,
            0.08,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xFFFFF7E8), borderRadius: BorderRadius.circular(24)),
              child: _Typewriter(
                t: t,
                at: 0.1,
                text: d.uncle,
                style: _h(19, color: const Color(0xFF3F2A14), weight: FontWeight.w800, height: 1.6),
              ),
            ),
          ),
        ],
      );
    }),

    // 12 · the summary
    _Slide(const [Color(0xFFE8480C), Color(0xFFB91C5C)], (context, t) {
      final rows = <(String, String, String)>[
        ('🧾', context.t('معاملة سجّلتها'), context.count(d.transactions)),
        if (d.savingsRate != null) ('💰', context.t('نسبة التوفير'), _pct(d.savingsRate!)),
        if (d.categories.isNotEmpty) ('🍽️', context.t('أكتر حاجة صرفت عليها'), d.categories.first.name),
        ('🔥', context.t('أطول سلسلة'), context.t('{0} يوم', [d.bestStreak])),
      ];
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _rise(t, 0.0, Text(context.t('ملخص {0}', [d.year]), style: _h(34))),
          const SizedBox(height: 22),
          _rise(
            t,
            0.05,
            rise: 60,
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
              child: Column(
                children: [
                  Text(
                    '${d.persona.emoji}  ${d.persona.title}',
                    textAlign: TextAlign.center,
                    style: _h(22, color: const Color(0xFF111827)),
                  ),
                  const SizedBox(height: 14),
                  for (final r in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Text(r.$1, style: const TextStyle(fontSize: 22)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              r.$2,
                              style: _h(14.5, color: const Color(0xFF6B7280), weight: FontWeight.w700),
                            ),
                          ),
                          Text(r.$3, style: _h(18, color: const Color(0xFF111827))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _rise(
            t,
            0.15,
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF111827), minimumSize: const Size.fromHeight(52)),
                    onPressed: () => FileActions.instance.shareText(_shareText(context, d, rows), title: context.t('ملخص {0}', [d.year])),
                    icon: const Icon(LucideIcons.share2, size: 18),
                    label: Text(context.t('شارك'), style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 1.5),
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: Text(context.t('خلصت'), style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _rise(t, 0.2, Text(context.t('المشاركة من غير أي مبالغ'), style: _muted.copyWith(fontSize: 12.5))),
        ],
      );
    }),
  ];
}

String _grams(String g) {
  final v = double.parse(g);
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(v * 10 == (v * 10).roundToDouble() ? 1 : 2);
}

/// What is shared: no amount — the counts, the rate, the persona.
String _shareText(BuildContext context, YearReviewData d, List<(String, String, String)> rows) => [
  context.t('ملخص {0} في مالي 🎉', [d.year]),
  '${d.persona.emoji} ${d.persona.title}',
  for (final r in rows) '${r.$1} ${r.$2}: ${r.$3}',
].join('\n');

// ---------------------------------------------------------------- pieces

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label, this.money, this.currency = 'EGP'});

  final String icon;
  final String value;
  final String label;
  final Money? money;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return _Glass(
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: _h(24)),
                Text(label, style: _muted.copyWith(fontSize: 13.5)),
              ],
            ),
          ),
          if (money != null) MoneyText(money!, currency: currency, style: _h(16)),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.emoji, required this.label, this.value, this.money, this.currency = 'EGP', this.countT, this.count});

  final String emoji;
  final String label;
  final String? value;
  final Money? money;
  final String currency;
  final Animation<double>? countT;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final figure = money != null
        ? MoneyText(money!, currency: currency, style: _h(22))
        : count != null
        ? _Count(countT!, count!, at: 0.25, style: _h(22))
        : Text(value ?? '', style: _h(22));
    return _Glass(
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                figure,
                Text(label, style: _muted.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
    ),
    child: child,
  );
}

/// A bar growing up from the floor, its figure above it.
class _Bar extends StatelessWidget {
  const _Bar({required this.t, required this.at, required this.share, required this.color, required this.label, required this.amount, required this.currency});

  final Animation<double> t;
  final double at;
  final double share;
  final Color color;
  final String label;
  final Money amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(
      parent: t,
      curve: Interval(at, at + 0.2, curve: Motion.settle),
    );
    return LayoutBuilder(
      builder: (context, box) => Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FittedBox(
            child: AnimatedMoneyText(amount, currency: currency, style: _h(18)),
          ),
          const SizedBox(height: 6),
          AnimatedBuilder(
            animation: a,
            builder: (_, _) => Container(
              height: math.max(8, (box.maxHeight - 64) * share * a.value),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 8),
          Text(label, style: _h(16, weight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// The twelve months' spending, drawn from January as the slide runs, the dearest and the calmest marked.
class _MonthsChart extends StatelessWidget {
  const _MonthsChart({required this.t, required this.months, required this.top, this.calm});

  final Animation<double> t;
  final List<YearMonth> months;
  final int top;
  final int? calm;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(
      parent: t,
      curve: const Interval(0.05, 0.32, curve: Curves.easeInOutCubic),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, _) => CustomPaint(size: Size.infinite, painter: _ChartPainter(months, a.value, top, calm)),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.months, this.progress, this.top, this.calm);

  final List<YearMonth> months;
  final double progress;
  final int top;
  final int? calm;

  @override
  void paint(Canvas canvas, Size size) {
    if (months.isEmpty) return;
    final maxM = months.map((m) => m.expenses).reduce((a, b) => a > b ? a : b);
    Offset at(int i) => Offset(size.width * i / (months.length - 1), size.height - 14 - (size.height - 34) * months[i].expenses.shareOf(maxM));
    final points = [for (var i = 0; i < months.length; i++) at(i)];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final p0 = points[i - 1], p1 = points[i];
      final mid = (p0.dx + p1.dx) / 2;
      path.cubicTo(mid, p0.dy, mid, p1.dy, p1.dx, p1.dy);
    }
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress);
    final fill = Path.from(drawn)
      ..lineTo(metric.getTangentForOffset(metric.length * progress)?.position.dx ?? 0, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.35), Colors.white.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      drawn,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    void mark(int month, Color color) {
      final i = month - 1;
      if (progress < i / (months.length - 1)) return;
      final p = points[i];
      canvas.drawCircle(p, 11, Paint()..color = color.withValues(alpha: 0.35));
      canvas.drawCircle(p, 6.5, Paint()..color = color);
      canvas.drawCircle(
        p,
        6.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    mark(top, const Color(0xFFFF6B6B));
    if (calm != null) mark(calm!, const Color(0xFF5EEAD4));
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.progress != progress || old.months != months;
}

/// A card turning over to face the reader.
class _Flip extends StatelessWidget {
  const _Flip({required this.t, required this.at, required this.child, this.full = false});

  final Animation<double> t;
  final double at;
  final Widget child;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(
      parent: t,
      curve: Interval(at, at + 0.16, curve: Curves.easeOutBack),
    );
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, child) {
        final v = a.value.clamp(0.0, 1.2);
        return Opacity(
          opacity: a.value.clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY((1 - v) * math.pi / 2),
            child: child,
          ),
        );
      },
    );
  }
}

/// A gentle beat once the slide has settled.
class _Pulse extends StatelessWidget {
  const _Pulse({required this.t, required this.child});

  final Animation<double> t;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: t,
    child: child,
    builder: (_, child) {
      final appear = Curves.elasticOut.transform(const Interval(0.08, 0.3).transform(t.value));
      final beat = 1 + 0.04 * math.sin(t.value * math.pi * 10);
      return Transform.scale(scale: appear * (t.value > 0.3 ? beat : 1), child: child);
    },
  );
}

/// The words appearing letter by letter.
class _Typewriter extends StatelessWidget {
  const _Typewriter({required this.t, required this.at, required this.text, required this.style});

  final Animation<double> t;
  final double at;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: t, curve: Interval(at, math.min(1, at + 0.4)));
    return AnimatedBuilder(
      animation: a,
      builder: (_, _) {
        final n = (text.characters.length * a.value).round();
        // The full text keeps its place (invisible) so the bubble doesn't grow line by line.
        return Stack(
          children: [
            Text(text, style: style.copyWith(color: Colors.transparent)),
            Text(text.characters.take(n).toString(), style: style),
          ],
        );
      },
    );
  }
}

/// Floating dots behind every screen.
class _Sparkles extends StatefulWidget {
  const _Sparkles();

  @override
  State<_Sparkles> createState() => _SparklesState();
}

class _SparklesState extends State<_Sparkles> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: _SparklePainter(_c))),
  );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.c) : super(repaint: c);

  final Animation<double> c;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 22; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = 0.3 + rnd.nextDouble() * 0.7;
      final y = (rnd.nextDouble() * size.height - c.value * size.height * speed) % size.height;
      final r = 1.5 + rnd.nextDouble() * 3;
      paint.color = Colors.white.withValues(alpha: 0.08 + rnd.nextDouble() * 0.14);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => false;
}

// ---------------------------------------------------------------- before it opens

class _Locked extends StatelessWidget {
  const _Locked({required this.data});

  final YearReviewData data;

  @override
  Widget build(BuildContext context) {
    final left = (data.required - data.transactions).clamp(0, data.required);
    final share = data.required == 0 ? 1.0 : data.transactions / data.required;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B1E9A), Color(0xFFE8480C)]),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: context.t('إغلاق'),
                  icon: const Icon(LucideIcons.x, color: Colors.white),
                ),
              ),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: share.clamp(0, 1)),
                duration: context.motion(const Duration(milliseconds: 1200)),
                curve: Motion.settle,
                builder: (_, v, _) => SizedBox(
                  width: 180,
                  height: 180,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(value: v, strokeWidth: 12, strokeCap: StrokeCap.round, backgroundColor: Colors.white24, color: const Color(0xFFDCF05A)),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.lock, color: Colors.white, size: 30),
                          const SizedBox(height: 6),
                          Text('${data.transactions} / ${data.required}', textDirection: TextDirection.ltr, style: _h(24)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(context.t('ملخص {0} لسه بيتجهز', [data.year]), textAlign: TextAlign.center, style: _h(26)),
              const SizedBox(height: 10),
              Text(context.t('فاضل {0} معاملة ونجهزهولك.', [left]), textAlign: TextAlign.center, style: _muted.copyWith(fontSize: 17)),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF111827), minimumSize: const Size.fromHeight(54)),
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await showQuickAdd(context);
                  nav.maybePop();
                },
                icon: const Icon(LucideIcons.plus, size: 18),
                label: Text(context.t('أضف معاملة'), style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.action, required this.onAction});

  final IconData icon;
  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: context.t('إغلاق'),
            icon: const Icon(LucideIcons.x, color: Colors.white),
          ),
        ),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white70, size: 44),
                const SizedBox(height: 14),
                Text(title, style: _h(18, weight: FontWeight.w800)),
                const SizedBox(height: 14),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                  ),
                  onPressed: onAction,
                  child: Text(action),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
