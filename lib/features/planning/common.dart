import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';

/// The blue of money moved between the user's own wallets (web sky-500/300).
Color neutralFlow(MallyPalette p) => p.isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7);
Color neutralFlowSoft(MallyPalette p) => p.isDark ? const Color(0x2638BDF8) : const Color(0xFFE0F2FE);

/// "87.50%" as the server computed it; "—" when there is none.
String percentText(String? v) => v == null ? '—' : '$v%';

/// A page shown as one tab of another (the «التحليل» and «المساعدة» pages): the host has the bar, the title and the
/// background, so the page shows its body only. Pages it opens are routes of their own and show their bars again.
class EmbeddedPage extends InheritedWidget {
  const EmbeddedPage({super.key, required super.child});

  static bool of(BuildContext context) => context.getInheritedWidgetOfExactType<EmbeddedPage>() != null;

  @override
  bool updateShouldNotify(EmbeddedPage oldWidget) => false;
}

/// A P3 page: its own app bar and the page body on the ambient background.
class PlanningScaffold extends StatelessWidget {
  const PlanningScaffold({super.key, required this.title, required this.body, this.actions = const [], this.bottom});

  final String title;
  final Widget body;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    if (EmbeddedPage.of(context)) return body;
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: actions,
        bottom: bottom,
      ),
      body: AmbientBackground(child: body),
    );
  }
}

/// Loads [load] (again whenever a save anywhere changes the data, or [reloadKey] changes),
/// and shows its shape while loading, the server's reason when it fails, and the
/// previous figures — dimmed — while the next ones load, so nothing jumps.
class ServerView<T> extends StatefulWidget {
  const ServerView({super.key, required this.load, required this.builder, this.reloadKey, this.skeleton});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final Object? reloadKey;
  final Widget? skeleton;

  @override
  State<ServerView<T>> createState() => _ServerViewState<T>();
}

class _ServerViewState<T> extends State<ServerView<T>> {
  T? _data;
  WriteFailure? _error;
  bool _loading = false;
  int _generation = 0;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reload();
      _repos.changes.addListener(_reload);
    });
  }

  @override
  void didUpdateWidget(ServerView<T> old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) _reload();
  }

  @override
  void dispose() {
    _repos.changes.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    if (mounted) setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted || generation != _generation) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } on WriteFailure catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = _data;
    final error = _error;
    if (data == null) {
      if (error != null) {
        return ListView(padding: const EdgeInsets.all(16), children: [
          GlassSurface(
            child: StateMessage(
              icon: error.code == 'SERVER_ONLY' ? LucideIcons.serverOff : LucideIcons.cloudOff,
              tone: error.code == 'SERVER_ONLY' ? StateTone.neutral : StateTone.error,
              title: context.t(error.code == 'SERVER_ONLY' ? 'هذه الشاشة تحتاج الاتصال بالخادم' : 'تعذر تحميل البيانات'),
              description: error.code == 'SERVER_ONLY' ? context.t('النسخة التجريبية لا تعرض أرقام تخطيط مخترعة.') : context.t(error.message),
              actionLabel: error.code == 'SERVER_ONLY' ? null : context.t('إعادة المحاولة'),
              onAction: error.code == 'SERVER_ONLY' ? null : _reload,
            ),
          ),
        ]);
      }
      return Semantics(
        label: context.t('جارٍ التحميل'),
        child: ExcludeSemantics(
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              widget.skeleton ??
                  const Shimmer(
                    child: Column(children: [
                      SkeletonBox(height: 150, radius: 22),
                      SizedBox(height: 12),
                      Row(children: [Expanded(child: SkeletonBox(height: 76, radius: 18)), SizedBox(width: 10), Expanded(child: SkeletonBox(height: 76, radius: 18))]),
                      SizedBox(height: 12),
                      SkeletonBox(height: 72, radius: 18),
                      SizedBox(height: 10),
                      SkeletonBox(height: 72, radius: 18),
                      SizedBox(height: 10),
                      SkeletonBox(height: 72, radius: 18),
                    ]),
                  ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      color: p.brandText,
      child: Stack(children: [
        AnimatedOpacity(opacity: _loading ? 0.6 : 1, duration: const Duration(milliseconds: 160), child: widget.builder(context, data, _reload)),
        if (error != null && !_loading)
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: Material(
              color: p.expenseSoft,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  Icon(LucideIcons.circleAlert, size: 16, color: p.expense),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t(error.message), style: TextStyle(fontSize: 12.5, color: p.expense))),
                  TextButton(onPressed: _reload, child: Text(context.t('إعادة المحاولة'))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A labelled figure (web StatTile).
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.child, this.hint});

  final String label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textMuted)),
        const SizedBox(height: 4),
        DefaultTextStyle.merge(style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong), child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child)),
        if (hint != null) ...[const SizedBox(height: 2), Text(hint!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.textFaint))],
      ]),
    );
  }
}

/// Two tiles per row on phones (three from 600 dp).
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final columns = c.maxWidth >= 600 ? 3 : 2;
        const gap = 10.0;
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [for (final child in children) SizedBox(width: width, child: child)]);
      });
}

/// A money figure coloured by its sign (web MoneyText colored).
class SignedMoney extends StatelessWidget {
  const SignedMoney(this.amount, {super.key, this.signed = false, this.style, this.currency = 'EGP'});

  final Money amount;
  final bool signed;
  final TextStyle? style;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return MoneyText(amount, signed: signed, currency: currency, style: style, color: amount.isNegative ? p.expense : (amount.isPositive && signed ? p.income : null));
  }
}

/// A status pill in one of four tones.
enum Tone { neutral, brand, good, warn, bad }

class ToneBadge extends StatelessWidget {
  const ToneBadge({super.key, required this.label, required this.tone});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      Tone.good => (p.incomeSoft, p.income),
      Tone.warn => (p.warningSoft, p.warning),
      Tone.bad => (p.expenseSoft, p.expense),
      Tone.brand => (p.brandSoft, p.brandText),
      Tone.neutral => (p.neutralSoft, p.textMuted),
    };
    return DotBadge(label: label, background: bg, foreground: fg);
  }
}

/// A section heading inside a page.
class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key, this.action, this.top = 22});

  final String title;
  final Widget? action;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 8),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.palette.textStrong)))),
          ?action,
        ]),
      );
}

/// One labelled figure in a report section (web Row): the label, its hint, the value.
class FigureRow extends StatelessWidget {
  const FigureRow({super.key, required this.label, required this.value, this.hint, this.strong = false});

  final String label;
  final String? hint;
  final Widget value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      color: strong ? (p.isDark ? const Color(0x0AFFFFFF) : const Color(0x08000000)) : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w600, color: strong ? p.textStrong : p.text)),
            if (hint != null) Text(hint!, style: TextStyle(fontSize: 11, height: 1.4, color: p.textFaint)),
          ]),
        ),
        const SizedBox(width: 10),
        Flexible(child: DefaultTextStyle.merge(textAlign: TextAlign.end, style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w700, color: p.textStrong), child: value)),
      ]),
    );
  }
}

/// Rows in one surface, divided.
class FigureCard extends StatelessWidget {
  const FigureCard({super.key, required this.children, this.title, this.subtitle, this.trailing});

  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(title!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 11.5, height: 1.45, color: p.textMuted)),
                ]),
              ),
              ?trailing,
            ]),
          ),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0 || title != null) Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          children[i],
        ],
      ]),
    );
  }
}

/// « ‹ ديسمبر 2026 › »: a month or year at a time.
class PeriodStepper extends StatelessWidget {
  const PeriodStepper({super.key, required this.label, required this.onStep, this.canNext = true});

  final String label;
  final ValueChanged<int> onStep;
  final bool canNext;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(children: [
        IconButton(
          tooltip: context.t('السابق'),
          onPressed: () {
            HapticFeedback.selectionClick();
            onStep(-1);
          },
          icon: Icon(rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft, color: p.text),
        ),
        Expanded(child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong))),
        IconButton(
          tooltip: context.t('التالي'),
          onPressed: canNext
              ? () {
                  HapticFeedback.selectionClick();
                  onStep(1);
                }
              : null,
          icon: Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: canNext ? p.text : p.textFaint),
        ),
      ]),
    );
  }
}

/// The month a pushed P3 page starts on: the shell's selected month when there is one.
MonthPeriod startMonth(SelectedPeriod? period) => period?.value ?? MonthPeriod.of(DateTime.now());

/// A short note under a page (formulas, what counts).
class FootNote extends StatelessWidget {
  const FootNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(LucideIcons.info, size: 14, color: context.palette.textFaint)),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(fontSize: 11.5, height: 1.6, color: context.palette.textFaint))),
        ]),
      );
}

/// A coloured notice (info / warning / danger).
class Notice extends StatelessWidget {
  const Notice({super.key, required this.text, this.tone = Tone.brand, this.icon = LucideIcons.info, this.action});

  final String text;
  final Tone tone;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      Tone.warn => (p.warningSoft, p.warning),
      Tone.bad => (p.expenseSoft, p.expense),
      Tone.good => (p.incomeSoft, p.income),
      _ => (p.brandSoft, p.brandText),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 16, color: fg)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: TextStyle(fontSize: 12.5, height: 1.55, fontWeight: FontWeight.w600, color: fg)),
            ?action,
          ]),
        ),
      ]),
    );
  }
}
