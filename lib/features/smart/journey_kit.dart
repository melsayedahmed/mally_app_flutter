import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/server_repo.dart';
import '../../data/smart/smart_repositories.dart';
import '../../ui/widgets/glass.dart';
import 'streak_screen.dart';

// The visual pieces of «رحلتك المالية» (web features/gamification/ui.tsx):
// the level ring, progress bars, the streak pill, the league badge, rarity
// marks, the journey's stages, and the compact card on the home page.

bool _dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// The web's icon keys (ICONS in ui.tsx).
const journeyIcons = <String, IconData>{
  'sprout': LucideIcons.sprout,
  'banknote': LucideIcons.banknote,
  'layout': LucideIcons.layoutGrid,
  'target': LucideIcons.target,
  'brain': LucideIcons.brain,
  'trending': LucideIcons.trendingUp,
  'gem': LucideIcons.gem,
  'landmark': LucideIcons.landmark,
  'crown': LucideIcons.crown,
  'coins': LucideIcons.coins,
  'scroll': LucideIcons.scrollText,
  'flame': LucideIcons.flame,
  'trophy': LucideIcons.trophy,
  'piggy': LucideIcons.piggyBank,
  'shield': LucideIcons.shield,
  'clipboard': LucideIcons.clipboardCheck,
  'compass': LucideIcons.compass,
};
IconData journeyIcon(String key) => journeyIcons[key] ?? LucideIcons.trophy;

/// The journey's stages (shared JOURNEY_STAGES).
const journeyStages = [
  (1, 'مبتدئ', 'sprout'),
  (2, 'متتبّع الأموال', 'banknote'),
  (5, 'المنظّم المالي', 'layout'),
  (10, 'واضع الأهداف', 'target'),
  (15, 'المخطّط المالي', 'brain'),
  (20, 'المستثمر', 'trending'),
  (30, 'باني الثروة', 'gem'),
  (40, 'استراتيجي الثروة', 'landmark'),
  (50, 'الخبير المالي', 'crown'),
];

enum BarTone { brand, amber, muted }

/// A slim progress bar; [value] 0–100.
class JourneyBar extends StatelessWidget {
  const JourneyBar({super.key, required this.value, this.tone = BarTone.brand, this.height = 8});

  final num value;
  final BarTone tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final v = (value.clamp(0, 100)) / 100;
    final fill = switch (tone) {
      BarTone.brand => dark ? const [MallyColors.brand400, MallyColors.brand500] : const [MallyColors.brand500, MallyColors.brand600],
      BarTone.amber => const [Color(0xFFFBBF24), Color(0xFFF59E0B)],
      BarTone.muted => dark ? const [MallyColors.slate600, MallyColors.slate600] : const [MallyColors.slate300, MallyColors.slate300],
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: dark ? MallyColors.slate800 : MallyColors.slate100,
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: v.toDouble(),
          child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(height), gradient: LinearGradient(colors: fill))),
        ),
      ),
    );
  }
}

/// The level number in a ring that fills toward the next level.
class LevelRing extends StatelessWidget {
  const LevelRing({super.key, required this.level, required this.percent, this.size = 64});

  final int level;
  final num percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final p = context.palette;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(percent: percent.toDouble(), track: dark ? MallyColors.slate800 : MallyColors.slate100, fill: dark ? MallyColors.brand400 : MallyColors.brand500),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(context.t('مستوى'), style: TextStyle(fontSize: size > 70 ? 11 : 9.5, height: 1, fontWeight: FontWeight.w600, color: p.textMuted)),
            Text('$level', style: TextStyle(fontSize: size > 70 ? 26 : 20, height: 1.1, fontWeight: FontWeight.w900, color: p.textStrong)),
          ]),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.percent, required this.track, required this.fill});

  final double percent;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 4;
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, stroke..color = track);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * (percent.clamp(0, 100) / 100), false, stroke..color = fill);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.percent != percent || old.fill != fill || old.track != track;
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.bg, required this.fg, required this.ring});

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final Color ring;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: Border.all(color: ring)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
        ]),
      );
}

/// «🔥 3 أيام» — the current streak; a tap opens «السلسلة».
class StreakPill extends StatelessWidget {
  const StreakPill({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final on = days > 0;
    final label = on ? '${context.count(days)} ${context.t(days == 1 ? 'يوم' : (days <= 10 ? 'أيام' : 'يوماً'))}' : context.t('لا سلسلة بعد');
    // A tap opens «السلسلة» (the goals and the calendar of active days).
    return Semantics(
      button: true,
      label: '${context.t('السلسلة')}: $label',
      child: InkWell(borderRadius: BorderRadius.circular(99), onTap: () => openStreak(context), child: _pill(context, on, dark, label)),
    );
  }

  Widget _pill(BuildContext context, bool on, bool dark, String label) {
    return _Pill(
      icon: LucideIcons.flame,
      label: label,
      bg: on ? (dark ? const Color(0x1AF97316) : const Color(0xFFFFF7ED)) : (dark ? MallyColors.slate800 : MallyColors.slate100),
      fg: on ? (dark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C)) : MallyColors.slate500,
      ring: on ? (dark ? const Color(0x33F97316) : const Color(0xFFFED7AA)) : (dark ? MallyColors.slate700 : MallyColors.slate200),
    );
  }
}

/// The monthly league (bronze / silver / gold / diamond).
class LeagueBadge extends StatelessWidget {
  const LeagueBadge({super.key, required this.league, required this.label});

  final String league;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final (bg, fg, ring) = switch (league) {
      'silver' => dark ? (const Color(0x66363B46), MallyColors.slate200, MallyColors.slate600) : (MallyColors.slate100, MallyColors.slate700, MallyColors.slate300),
      'gold' => dark ? (const Color(0x1AF59E0B), const Color(0xFFFCD34D), const Color(0x4DF59E0B)) : (const Color(0xFFFEF3C7), const Color(0xFF92400E), const Color(0xFFFCD34D)),
      'diamond' => dark ? (const Color(0x1A06B6D4), const Color(0xFF67E8F9), const Color(0x4D06B6D4)) : (const Color(0xFFCFFAFE), const Color(0xFF155E75), const Color(0xFF67E8F9)),
      _ => dark ? (const Color(0x1AF97316), const Color(0xFFFDBA74), const Color(0x33F97316)) : (const Color(0xFFFFEDD5), const Color(0xFF9A3412), const Color(0xFFFED7AA)),
    };
    return _Pill(icon: LucideIcons.shield, label: label, bg: bg, fg: fg, ring: ring);
  }
}

const rarityLabels = {'common': 'شائع', 'uncommon': 'غير شائع', 'rare': 'نادر', 'epic': 'ملحمي', 'legendary': 'أسطوري'};
const rarityOrder = ['common', 'uncommon', 'rare', 'epic', 'legendary'];

/// (chip/icon background, foreground, ring) of a rarity.
(Color, Color, Color) rarityColors(BuildContext context, String rarity) {
  final dark = _dark(context);
  return switch (rarity) {
    'uncommon' => dark ? (const Color(0x1A10B981), const Color(0xFF6EE7B7), const Color(0x4D10B981)) : (const Color(0xFFECFDF5), const Color(0xFF047857), const Color(0xFFA7F3D0)),
    'rare' => dark ? (const Color(0x1A0EA5E9), const Color(0xFF7DD3FC), const Color(0x4D0EA5E9)) : (const Color(0xFFF0F9FF), const Color(0xFF0369A1), const Color(0xFFBAE6FD)),
    'epic' => dark ? (const Color(0x1A8B5CF6), const Color(0xFFC4B5FD), const Color(0x4D8B5CF6)) : (const Color(0xFFF5F3FF), const Color(0xFF6D28D9), const Color(0xFFDDD6FE)),
    'legendary' => dark ? (const Color(0x33F59E0B), const Color(0xFFFCD34D), const Color(0x66F59E0B)) : (const Color(0xFFFFFBEB), const Color(0xFF92400E), const Color(0xFFFCD34D)),
    _ => dark ? (MallyColors.slate800, MallyColors.slate300, MallyColors.slate700) : (MallyColors.slate100, MallyColors.slate600, MallyColors.slate200),
  };
}

class RarityChip extends StatelessWidget {
  const RarityChip({super.key, required this.rarity});

  final String rarity;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, _) = rarityColors(context, rarity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(context.t(rarityLabels[rarity] ?? rarity), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}

/// The journey's stages in a row: done, you are here, locked.
class JourneyStages extends StatelessWidget {
  const JourneyStages({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = _dark(context);
    var current = 0;
    for (var i = 0; i < journeyStages.length; i++) {
      if (level >= journeyStages[i].$1) current = i;
    }
    final line = dark ? MallyColors.brand400 : MallyColors.brand500;
    final idle = dark ? MallyColors.slate700 : MallyColors.slate200;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < journeyStages.length; i++)
          SizedBox(
            width: 104,
            child: Column(children: [
              Row(children: [
                Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : (i <= current ? line : idle))),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < current ? (dark ? MallyColors.brand500 : MallyColors.brand600) : (i == current ? (dark ? MallyColors.slate900 : Colors.white) : (dark ? MallyColors.slate800 : MallyColors.slate100)),
                    border: i == current ? Border.all(color: line, width: 2) : null,
                    boxShadow: i == current ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 3))] : null,
                  ),
                  child: Icon(
                    i > current ? LucideIcons.lock : journeyIcon(journeyStages[i].$3),
                    size: i > current ? 16 : 20,
                    color: i < current ? (dark ? MallyColors.slate950 : Colors.white) : (i == current ? (dark ? MallyColors.brand300 : MallyColors.brand700) : MallyColors.slate400),
                  ),
                ),
                Expanded(child: Container(height: 2, color: i == journeyStages.length - 1 ? Colors.transparent : (i < current ? line : idle))),
              ]),
              const SizedBox(height: 8),
              Text(
                context.t(journeyStages[i].$2),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: i == current ? p.brandText : (i < current ? p.text : MallyColors.slate400)),
              ),
              Text(context.t('من المستوى {0}', [journeyStages[i].$1]), style: TextStyle(fontSize: 11, color: p.textMuted)),
              if (i == current) Text(context.t('أنت هنا'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.brandText)),
            ]),
          ),
      ]),
    );
  }
}

/// «رحلتك المالية» on the home page (web GamificationWidget): level, progress to the next,
/// streak, league and rank, and this week's challenge. Opens the journey page.
class JourneyCard extends StatefulWidget {
  const JourneyCard({super.key, required this.onOpen});

  /// Opens the journey page (on [challenges] the challenges tab).
  final void Function(BuildContext context, {bool challenges}) onOpen;

  @override
  State<JourneyCard> createState() => _JourneyCardState();
}

class _JourneyCardState extends State<JourneyCard> {
  ProgressOverview? _o;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
      _repos.changes.addListener(_load);
    });
  }

  @override
  void dispose() {
    _repos.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final o = await _repos.parity.progress.overview();
      if (mounted) setState(() => _o = o);
    } catch (_) {
      // Like the web widget: nothing shown when the journey can't load (or in the demo build).
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    if (o == null) return const SizedBox.shrink();
    final p = context.palette;
    final l = o.level;
    final league = o.league;
    final weekly = o.challenges.where((c) => c.text('kind') == 'weekly' && !c.flag('completed')).firstOrNull ?? o.challenges.where((c) => c.text('kind') == 'weekly').firstOrNull;
    final next = l['nextLevelXp'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => widget.onOpen(context),
            child: Row(children: [
              LevelRing(level: l.intOr('level', 1), percent: l.intOr('progressPercent')),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t('رحلتك المالية'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted)),
                  Text(context.t(l.text('title')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: p.textStrong)),
                  const SizedBox(height: 8),
                  JourneyBar(value: l.intOr('progressPercent')),
                  const SizedBox(height: 6),
                  Text(
                    next == null
                        ? context.t('{0} نقطة — أعلى مستوى', [context.count(l.intOr('totalXp'))])
                        : context.t('{0} / {1} نقطة · {2} للمستوى {3}', [context.count(l.intOr('totalXp')), context.count((next as num).toInt()), context.count(l.intOr('xpToNext')), l.intOr('level') + 1]),
                    style: TextStyle(fontSize: 11.5, color: p.textMuted),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StreakPill(days: o.streak.intOr('current')),
            if (league != null) LeagueBadge(league: league.text('league'), label: context.t(league.text('label'))),
            if (league?['rank'] != null) Text('#${league!.intOr('rank')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.textMuted)),
          ]),
          if (weekly != null) ...[
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onOpen(context, challenges: true),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: p.cardBorder)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(context.t('تحدي الأسبوع'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted))),
                    Text('+${context.count(weekly.intOr('xp'))}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText)),
                  ]),
                  const SizedBox(height: 2),
                  Text(context.t(weekly.text('title')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                  const SizedBox(height: 8),
                  JourneyBar(value: weekly.intOr('target', 1) == 0 ? 0 : weekly.intOr('progress') * 100 / weekly.intOr('target', 1), tone: weekly.flag('completed') ? BarTone.brand : BarTone.amber, height: 6),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Text(
                        weekly.flag('completed')
                            ? context.t('مكتمل ✓')
                            : '${context.count(weekly.intOr('progress'))} / ${context.count(weekly.intOr('target'))} ${context.t(weekly.text('unit'))}${weekly['daysLeft'] == null ? '' : ' · ${weekly.intOr('daysLeft') == 0 ? context.t('آخر يوم') : context.t('متبقٍ {0} {1}', [weekly.intOr('daysLeft'), context.t(weekly.intOr('daysLeft') == 1 ? 'يوم' : 'أيام')])}'}',
                        style: TextStyle(fontSize: 11, color: p.textMuted),
                      ),
                    ),
                    Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, size: 14, color: p.textMuted),
                  ]),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
