import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/files/file_actions.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/smart/smart_repositories.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';

const _orange = Color(0xFFEA580C);
const _orangeSoft = Color(0xFFFFF7ED);

Future<void> openStreak(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StreakScreen()));

String _thisMonth() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}';
}

String _shift(String month, int by) {
  final y = int.parse(month.substring(0, 4));
  final m = int.parse(month.substring(5, 7));
  final d = DateTime(y, m + by);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

/// «يوماً متتالياً» / «أيام متتالية», after a count.
String _inARow(BuildContext context, int d) => context.t(d >= 3 && d <= 10 ? 'أيام متتالية' : 'يوماً متتالياً');

/// «السلسلة» (web StreakPage): the run of days you recorded something, what to do today, the goals on the way
/// (each milestone's points), your best run and active days, and a month calendar of the days you were active.
/// Everything is the server's; opening the page records nothing.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  String _month = _thisMonth();

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('السلسلة'),
      body: ServerView<StreakDetail>(
        reloadKey: _month,
        load: () => repos.parity.progress.streak(month: _month),
        builder: (context, s, _) => ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            _Hero(s: s),
            const SizedBox(height: 12),
            _Goals(s: s),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Stat(icon: LucideIcons.trophy, value: context.count(s.best), label: context.t('أطول سلسلة'))),
              const SizedBox(width: 8),
              Expanded(child: _Stat(icon: LucideIcons.star, value: context.count(s.totalActiveDays), label: context.t('أيام نشطة'))),
              const SizedBox(width: 8),
              Expanded(child: _Stat(icon: LucideIcons.calendarDays, value: context.count(s.activeDays.length), label: s.month == _thisMonth() ? context.t('أيام هذا الشهر') : context.t('أيام {0}', [_monthTitle(context, s.month)]))),
            ]),
            const SizedBox(height: 12),
            _Calendar(s: s, month: _month, onMonth: (m) => setState(() => _month = m)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: context.t('مشاركة السلسلة'),
              icon: LucideIcons.share2,
              onPressed: () => FileActions.instance.shareText(
                s.current > 0 ? context.t('سلسلتي في مالي: {0} {1} بسجّل فيها فلوسي 🔥', [context.count(s.current), _inARow(context, s.current)]) : context.t('بدأت أنظّم فلوسي في مالي 🔥'),
                title: context.t('مشاركة السلسلة'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _monthTitle(BuildContext context, String month) => context.monthLabel(int.parse(month.substring(0, 4)), int.parse(month.substring(5, 7)));

class _Hero extends StatelessWidget {
  const _Hero({required this.s});

  final StreakDetail s;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final on = s.current > 0;
    final main = on ? _orange : (p.isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));
    final message = s.activeToday
        ? context.t('سجّلت النهارده — السلسلة مكمّلة. ارجع بكرة عشان توصل {0}.', [context.count(s.current + 1)])
        : on
            ? context.t('سجّل أي عملية مالية النهارده عشان توصل {0}.', [context.count(s.current + 1)])
            : context.t('سجّل أي عملية مالية النهارده عشان تبدأ سلسلة جديدة.');
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      child: Column(children: [
        SizedBox(
          width: 140,
          height: 140,
          child: Stack(alignment: Alignment.center, children: [
            Container(decoration: BoxDecoration(shape: BoxShape.circle, color: main.withValues(alpha: 0.10))),
            Container(width: 108, height: 108, decoration: BoxDecoration(shape: BoxShape.circle, color: main.withValues(alpha: 0.20))),
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(shape: BoxShape.circle, color: main, boxShadow: [if (on) BoxShadow(color: _orange.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))]),
              child: const Icon(LucideIcons.flame, color: Colors.white, size: 38),
            ),
          ]),
        ),
        Text(context.count(s.current), style: TextStyle(fontSize: 58, height: 1.1, fontWeight: FontWeight.w900, color: on ? _orange : p.textFaint)),
        const SizedBox(height: 2),
        Text(_inARow(context, s.current), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.5, color: p.textMuted)),
      ]),
    );
  }
}

class _Goals extends StatelessWidget {
  const _Goals({required this.s});

  final StreakDetail s;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final goals = s.goals;
    final next = goals.where((g) => !g.reached).firstOrNull;
    final line = p.isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    return GlassSurface(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t('أهدافك'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < goals.length; i++)
            Expanded(
              child: Semantics(
                label: context.t(goals[i].reached ? 'هدف {0} يوم — تحقق' : 'هدف {0} يوم', [goals[i].days]),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : (goals[i].reached ? _orange : line))),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: goals[i].reached ? _orange : (goals[i] == next ? (p.isDark ? const Color(0x1AF97316) : _orangeSoft) : p.card),
                        border: Border.all(color: goals[i].reached || goals[i] == next ? _orange : line, width: 2),
                      ),
                      child: goals[i].reached ? const Icon(LucideIcons.flame, size: 16, color: Colors.white) : null,
                    ),
                    Expanded(child: Container(height: 2, color: i == goals.length - 1 ? Colors.transparent : (goals[i + 1].reached ? _orange : line))),
                  ]),
                  const SizedBox(height: 6),
                  Text('${goals[i].days}', style: TextStyle(fontSize: 13, fontWeight: goals[i] == next ? FontWeight.w900 : FontWeight.w500, color: goals[i] == next ? p.textStrong : p.textFaint)),
                  if (goals[i].xp != null) Text('+${context.count(goals[i].xp!)}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _orange)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.isDark ? const Color(0x1AF97316) : _orangeSoft),
          child: Icon(icon, size: 16, color: _orange),
        ),
        const SizedBox(height: 8),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: p.textStrong))),
        Text(label, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.3, color: p.textMuted)),
      ]),
    );
  }
}

/// The month, Saturday first: active days filled, today ringed; back no further than the first active day.
class _Calendar extends StatelessWidget {
  const _Calendar({required this.s, required this.month, required this.onMonth});

  final StreakDetail s;
  final String month;
  final ValueChanged<String> onMonth;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final y = int.parse(month.substring(0, 4));
    final m = int.parse(month.substring(5, 7));
    final length = DateTime(y, m + 1, 0).day;
    final lead = (DateTime(y, m).weekday + 1) % 7; // Saturday = 0 (DateTime.weekday: Monday 1 … Sunday 7)
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final active = s.activeDays;
    final first = s.firstActiveDay;
    final canBack = first != null && first.substring(0, 7).compareTo(month) < 0;
    final canForward = month.compareTo(_thisMonth()) < 0;
    // Saturday first: the usual one-letter names in Arabic, three letters in English.
    final weekdays = context.isEnglish ? const ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'] : const ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(_monthTitle(context, month), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
          IconButton(tooltip: context.t('الشهر السابق'), onPressed: canBack ? () => onMonth(_shift(month, -1)) : null, icon: const Icon(LucideIcons.chevronRight)),
          IconButton(tooltip: context.t('الشهر التالي'), onPressed: canForward ? () => onMonth(_shift(month, 1)) : null, icon: const Icon(LucideIcons.chevronLeft)),
        ]),
        const SizedBox(height: 6),
        Row(children: [for (final w in weekdays) Expanded(child: Center(child: Text(w, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textFaint))))]),
        const SizedBox(height: 6),
        for (var row = 0; row * 7 < lead + length; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: Builder(builder: (context) {
                    final dayNo = row * 7 + col - lead + 1;
                    if (dayNo < 1 || dayNo > length) return const SizedBox(height: 36);
                    final key = '$month-${dayNo.toString().padLeft(2, '0')}';
                    final on = active.contains(key);
                    final future = key.compareTo(today) > 0;
                    return Semantics(
                      label: on ? '$key — ${context.t('نشط')}' : key,
                      child: Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: on ? _orange : null,
                            border: key == today && !on ? Border.all(color: const Color(0xFFFDBA74), width: 2) : null,
                          ),
                          child: Text(context.count(dayNo), style: TextStyle(fontSize: 13.5, fontWeight: on ? FontWeight.w800 : FontWeight.w500, color: on ? Colors.white : (future ? p.textFaint : p.text))),
                        ),
                      ),
                    );
                  }),
                ),
            ]),
          ),
      ]),
    );
  }
}
