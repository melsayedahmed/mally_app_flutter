import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/server_repo.dart';
import '../../data/smart/smart_repositories.dart';
import '../../data/wallets/wallets_repository.dart' show WriteFailure;
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/member_photo.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'journey_kit.dart';
import 'progress_screens.dart' show SavingsGoalsFormScreen;

const _difficultyLabels = {'easy': 'سهل', 'medium': 'متوسط', 'hard': 'صعب'};
const _kindLabels = {'daily': 'يومي', 'weekly': 'أسبوعي', 'monthly': 'شهري', 'once': 'طويل المدى'};
const _challengeCategories = {'savings': 'الادخار', 'spending': 'المصروفات', 'consistency': 'الاستمرارية', 'debt': 'الديون', 'planning': 'التخطيط'};
const _achievementCategories = {
  'tracking': 'التسجيل',
  'savings': 'الادخار',
  'planning': 'التخطيط والميزانية',
  'consistency': 'الاستمرارية',
  'debt': 'إدارة الديون',
  'investing': 'الاستثمار',
  'mastery': 'محطات الرحلة',
};
const _xpCategories = {
  'onboarding': 'البداية',
  'tracking': 'التسجيل',
  'organizing': 'التنظيم',
  'investing': 'الاستثمار',
  'planning': 'التخطيط',
  'reports': 'التقارير',
  'consistency': 'الاستمرارية',
  'challenges': 'التحديات',
  'achievements': 'الإنجازات',
};

/// «رحلتي المالية» (web ProgressPage): the profile header (level, streak,
/// league, achievements) and five tabs — overview (the journey's stages,
/// running challenges, the closest achievements, how to earn points),
/// challenges (with savings goals and the monthly review), achievements,
/// the leaderboard and the points history. Everything is the server's.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.initialTab = 0});

  /// 0 overview · 1 challenges · 2 achievements · 3 leaderboard · 4 history.
  final int initialTab;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late int _tab = widget.initialTab;

  static const _tabs = [
    ('نظرة عامة', LucideIcons.layoutDashboard),
    ('التحديات', LucideIcons.target),
    ('الإنجازات', LucideIcons.award),
    ('المتصدرون', LucideIcons.trophy),
    ('سجل النقاط', LucideIcons.history),
  ];

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.progress;
    return PlanningScaffold(
      title: context.t('رحلتي المالية'),
      body: ServerView<ProgressOverview>(
        load: repo.overview,
        builder: (context, o, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          _ProfileHeader(o: o),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < _tabs.length; i++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoicePill(label: context.t(_tabs[i].$1), icon: _tabs[i].$2, selected: _tab == i, onTap: () => setState(() => _tab = i)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          switch (_tab) {
            0 => _Overview(o: o, openTab: (t) => setState(() => _tab = t)),
            1 => _ChallengesCenter(o: o),
            2 => _Achievements(items: o.achievements),
            3 => const _Leaderboard(),
            _ => const _XpHistory(),
          },
        ]),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.o});

  final ProgressOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = o.level;
    final m = o.j['milestone'] as Json?;
    final league = o.league;
    final unlocked = o.achievements.where((a) => a['unlockedAt'] != null).length;
    Widget box(String label, Widget value, String hint) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.cardBorder)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.textMuted)),
              const SizedBox(height: 5),
              FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: value),
              const SizedBox(height: 3),
              Text(hint, maxLines: 2, style: TextStyle(fontSize: 10.5, color: p.textMuted)),
            ]),
          ),
        );
    return HeroSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          LevelRing(level: l.intOr('level', 1), percent: l.intOr('progressPercent'), size: 88),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('المستوى {0}', [l.intOr('level', 1)]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted)),
              Text(context.t(l.text('title')), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: p.textStrong)),
              const SizedBox(height: 8),
              JourneyBar(value: l.intOr('progressPercent'), height: 10),
              const SizedBox(height: 6),
              Text(
                l['nextLevelXp'] == null
                    ? context.t('وصلت إلى أعلى مستوى · {0} نقطة', [context.count(l.intOr('totalXp'))])
                    : '${context.count(l.intOr('totalXp'))} ${context.t('/ {0} نقطة · {1} نقطة للمستوى {2} ({3}%)', [context.count(l.intOr('nextLevelXp')), context.count(l.intOr('xpToNext')), l.intOr('level') + 1, l.intOr('progressPercent')])}',
                style: TextStyle(fontSize: 12, color: p.textMuted),
              ),
            ]),
          ),
        ]),
        if (m != null) ...[
          const SizedBox(height: 10),
          Text(
            context.t('المرحلة التالية {0} نقطة · مكافأة {1} نقطة · باقي {2}', [context.count(m.intOr('next')), context.count(m.intOr('bonus')), context.count((m.intOr('next') - l.intOr('totalXp')).clamp(0, 1 << 30))]),
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
          const SizedBox(height: 5),
          JourneyBar(value: m.intOr('progressPercent'), height: 6),
        ],
        const SizedBox(height: 12),
        Row(children: [
          box(context.t('السلسلة'), StreakPill(days: o.streak.intOr('current')), context.t('الأطول {0}', [context.count(o.streak.intOr('best'))])),
          const SizedBox(width: 8),
          box(
            context.t('الدوري'),
            league == null ? const Text('—') : LeagueBadge(league: league.text('league'), label: context.t(league.text('label'))),
            league?['rank'] != null ? context.t('المركز #{0} من {1}', [league!.intOr('rank'), context.count(league.intOr('members'))]) : context.t('اكسب نقاطاً لتظهر'),
          ),
          const SizedBox(width: 8),
          box(context.t('الإنجازات'), Text('$unlocked/${o.achievements.length}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong)), context.t('مفتوحة')),
        ]),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, this.subtitle, this.icon, this.action, required this.child});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (icon != null) ...[Icon(icon, size: 17, color: p.brandText), const SizedBox(width: 8)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: p.textStrong)),
                if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: p.textMuted)),
              ]),
            ),
            ?action,
          ]),
          const SizedBox(height: 8),
          child,
        ]),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.o, required this.openTab});

  final ProgressOverview o;
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = o.challenges.where((c) => !c.flag('completed') && c.text('kind') != 'once').take(3).toList();
    final locked = o.lockedChallenges.length;
    double ratio(Json a) => a.intOr('target', 1) == 0 ? 0 : a.intOr('progress') / a.intOr('target', 1);
    final next = o.achievements.where((a) => a['unlockedAt'] == null).toList()..sort((x, y) => ratio(y).compareTo(ratio(x)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Card(title: context.t('رحلتك المالية'), subtitle: context.t('كل مرحلة تعكس عاداتك المالية، لا حجم أموالك'), icon: LucideIcons.sparkles, child: JourneyStages(level: o.level.intOr('level', 1))),
      if (active.isNotEmpty) ...[
        Row(children: [
          Expanded(child: Text(context.t('تحديات جارية'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p.textStrong))),
          TextButton(onPressed: () => openTab(1), child: Text(context.t('كل التحديات') + (locked > 0 ? context.t(' · {0} مقفل', [locked]) : ''))),
        ]),
        for (final c in active) ChallengeCard(c: c),
      ],
      if (next.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(context.t('الأقرب للفتح'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p.textStrong)),
        const SizedBox(height: 8),
        for (final a in next.take(3)) AchievementCard(a: a),
      ],
      const SizedBox(height: 4),
      _HowToEarn(rules: o.j.list('rules')),
    ]);
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.c});

  final Json c;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (c.text('difficulty')) {
      'easy' => (p.incomeSoft, p.income),
      'hard' => (p.expenseSoft, p.expense),
      _ => (p.warningSoft, p.warning),
    };
    Widget chip(String t, Color b, Color f) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: b, borderRadius: BorderRadius.circular(99)),
          child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: f)),
        );
    return Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      chip(context.t(_challengeCategories[c.text('category')] ?? c.text('category')), p.neutralSoft, p.textMuted),
      chip(context.t(_difficultyLabels[c.text('difficulty')] ?? c.text('difficulty')), bg, fg),
      Text(context.t(_kindLabels[c.text('kind')] ?? c.text('kind')), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.textFaint)),
    ]);
  }
}

String _daysText(BuildContext c, int d) => d == 0
    ? c.t('آخر يوم')
    : d == 1
        ? c.t('متبقٍ يوم')
        : d == 2
            ? c.t('متبقٍ يومان')
            : c.t('متبقٍ {0} {1}', [d, c.t(d <= 10 ? 'أيام' : 'يوماً')]);

/// A challenge with its progress (web ChallengeCard).
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key, required this.c});

  final Json c;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = c.flag('completed');
    final target = c.intOr('target', 1);
    final pct = target == 0 ? 0 : (c.intOr('progress') * 100 ~/ target).clamp(0, 100);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: done ? p.brandSoft.withValues(alpha: 0.5) : p.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: done ? p.brandText.withValues(alpha: 0.3) : p.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Meta(c: c),
                const SizedBox(height: 6),
                Text(context.t(c.text('title')), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(99)),
              child: Text('+${context.count(c.intOr('xp'))}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(context.t(c.text('description')), style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
          const SizedBox(height: 10),
          JourneyBar(value: pct, tone: done ? BarTone.brand : BarTone.amber),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: done
                  ? Row(children: [
                      Icon(LucideIcons.circleCheck, size: 14, color: p.brandText),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          context.t('مكتمل') + (c['completedAt'] != null ? ' · ${context.longDate(parseDay(c.text('completedAt').substring(0, 10)))}' : ''),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText),
                        ),
                      ),
                    ])
                  : Text('${context.count(c.intOr('progress'))} / ${context.count(target)} ${context.t(c.text('unit'))} · $pct%', style: TextStyle(fontSize: 12, color: p.textMuted)),
            ),
            if (!done && c['daysLeft'] != null) ...[
              Icon(LucideIcons.clock, size: 12, color: p.textMuted),
              const SizedBox(width: 3),
              Text(c.text('kind') == 'daily' ? context.t('ينتهي اليوم') : _daysText(context, c.intOr('daysLeft')), style: TextStyle(fontSize: 12, color: p.textMuted)),
            ],
          ]),
          if (c['startsOn'] != null && c['endsOn'] != null && c.text('kind') != 'daily')
            Text('${context.t('من')} ${context.longDate(parseDay(c.text('startsOn')))} ${context.t('إلى')} ${context.longDate(parseDay(c.text('endsOn')))}', style: TextStyle(fontSize: 11, color: p.textFaint)),
          if (c.flag('settlesAfterPeriod') && !done) Text(context.t('يُحتسب عند نهاية الشهر من سجلاتك الفعلية.'), style: TextStyle(fontSize: 11, color: p.textMuted)),
        ]),
      ),
    );
  }
}

class _ChallengesCenter extends StatefulWidget {
  const _ChallengesCenter({required this.o});

  final ProgressOverview o;

  @override
  State<_ChallengesCenter> createState() => _ChallengesCenterState();
}

class _ChallengesCenterState extends State<_ChallengesCenter> {
  String _view = 'active';
  String? _category;

  static const _views = [
    ('active', 'النشطة'),
    ('daily', 'اليومية'),
    ('weekly', 'الأسبوعية'),
    ('monthly', 'الشهرية'),
    ('once', 'طويلة المدى'),
    ('completed', 'المكتملة'),
    ('locked', 'المقفلة'),
    ('history', 'السجل'),
  ];

  Widget _locked(BuildContext context, Json c) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: p.cardBorder, width: 1.2)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: p.neutralSoft, borderRadius: BorderRadius.circular(10)), child: Icon(LucideIcons.lock, size: 16, color: p.textFaint)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Meta(c: c),
              const SizedBox(height: 4),
              Text('${context.t(c.text('title'))}  +${context.count(c.intOr('xp'))}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
              Text(context.t(c.text('description')), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
              const SizedBox(height: 4),
              Text(context.t(c.text('reason')), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.warning)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _history(BuildContext context, List<Json> items) {
    final p = context.palette;
    String period(String k) {
      if (RegExp(r'^\d{4}-\d{2}$').hasMatch(k)) return context.monthLabel(int.parse(k.substring(0, 4)), int.parse(k.substring(5)));
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(k)) return context.longDate(parseDay(k));
      return '';
    }

    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (final h in items)
          ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: h.text('status') == 'completed' ? p.brandSoft : p.neutralSoft,
              child: Icon(h.text('status') == 'completed' ? LucideIcons.circleCheck : LucideIcons.clock, size: 16, color: h.text('status') == 'completed' ? p.brandText : p.textFaint),
            ),
            title: Text(context.t(h.text('title')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong)),
            subtitle: Text(
              [context.t(_kindLabels[h.text('kind')] ?? ''), period(h.text('periodKey')), context.t(_challengeCategories[h.text('category')] ?? '')].where((x) => x.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 11.5, color: p.textMuted),
            ),
            trailing: h.text('status') == 'completed'
                ? Text('+${context.count(h.intOr('xp'))}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText))
                : Text(context.t('انتهى · {0}/{1}', [h.intOr('progress'), h.intOr('target')]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final o = widget.o;
    List<Json> byCategory(List<Json> l) => _category == null ? l : [for (final c in l) if (c.text('category') == _category) c];
    final current = byCategory(o.challenges);
    final list = switch (_view) {
      'active' => [for (final c in current) if (!c.flag('completed')) c],
      'completed' => [for (final c in current) if (c.flag('completed')) c],
      'daily' || 'weekly' || 'monthly' || 'once' => [for (final c in current) if (c.text('kind') == _view) c],
      _ => const <Json>[],
    };
    final activeCount = o.challenges.where((c) => !c.flag('completed')).length;
    final locked = byCategory(o.lockedChallenges);
    final history = byCategory(o.j.list('challengeHistory'));
    Widget empty(IconData icon, String title, [String? text]) => EmptyCard(icon: icon, title: context.t(title), text: text == null ? null : context.t(text));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (k, label) in _views)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChoicePill(label: context.t(label) + (k == 'active' && activeCount > 0 ? ' $activeCount' : ''), selected: _view == k, onTap: () => setState(() => _view = k)),
            ),
        ]),
      ),
      const SizedBox(height: 6),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoicePill(label: context.t('كل التصنيفات'), selected: _category == null, onTap: () => setState(() => _category = null))),
          for (final c in _challengeCategories.entries)
            Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoicePill(label: context.t(c.value), selected: _category == c.key, onTap: () => setState(() => _category = c.key))),
        ]),
      ),
      const SizedBox(height: 10),
      if (_view == 'locked')
        if (locked.isEmpty) empty(LucideIcons.shieldCheck, 'كل التحديات متاحة لك') else ...[for (final c in locked) _locked(context, c)]
      else if (_view == 'history')
        if (history.isEmpty) empty(LucideIcons.history, 'لا يوجد سجل بعد', 'التحديات المكتملة والمنتهية تظهر هنا.') else _history(context, history)
      else if (list.isEmpty)
        empty(LucideIcons.target, _view == 'completed' ? 'لم تكمل تحدياً في هذه الفترة بعد' : 'لا توجد تحديات هنا الآن', _view == 'active' ? 'أحسنت! أكملت كل تحديات الفترة الحالية.' : null)
      else
        for (final c in list) ChallengeCard(c: c),
      const SizedBox(height: 4),
      Text(
        context.t('التقدم يُحسب تلقائياً من سجلاتك الفعلية ولا يمكن إكمال تحدٍّ يدوياً. كل مكافأة تُمنح مرة واحدة لكل فترة، ولا تُسحب بعد منحها. لا يكافئ أي تحدٍّ الاقتراض أو زيادة الصرف.'),
        style: TextStyle(fontSize: 12, height: 1.6, color: p.textMuted),
      ),
      const SizedBox(height: 12),
      _SavingsGoalsCard(o: o),
      _MonthlyReviewCard(o: o),
    ]);
  }
}

class _SavingsGoalsCard extends StatelessWidget {
  const _SavingsGoalsCard({required this.o});

  final ProgressOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final g = o.goals;
    final target = g['monthlySavingsTarget'] == null ? null : Money.parse('${g['monthlySavingsTarget']}');
    final saved = Money.parse(g.text('savedThisMonth', '0'));
    final next = g['monthlyTargetNext'] as Json?;
    return _Card(
      title: context.t('أهداف الادخار'),
      subtitle: context.t('خاصة بك وحدك — لا تظهر في لوحة المتصدرين'),
      icon: LucideIcons.piggyBank,
      action: TextButton(onPressed: () => openForm(context, SavingsGoalsFormScreen(goals: g)), child: Text(context.t(target != null || g['emergencyFundTarget'] != null ? 'تعديل' : 'تحديد الأهداف'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (g.intOr('savingsWallets') == 0)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: p.warningSoft, borderRadius: BorderRadius.circular(12)),
            child: Text(context.t('حدد محفظة ادخار من المحافظ (تعديل المحفظة ← «محفظة ادخار») لتُحسب إيداعاتك في تحديات الادخار.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.warning)),
          ),
        Row(children: [
          Expanded(child: Text(context.t('ادّخرت هذا الشهر'), style: TextStyle(color: p.textMuted))),
          Text(moneyLabel(context, saved) + (target == null ? '' : ' / ${moneyLabel(context, target)}'), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
        ]),
        if (target != null && target.isPositive) ...[const SizedBox(height: 6), JourneyBar(value: (saved.shareOf(target) * 100).clamp(0, 100), height: 6)],
        if (next != null)
          Text('${context.t('من {0}:', [next.text('from')])} ${next['amount'] == null ? context.t('بدون هدف') : moneyLabel(context, Money.parse(next.text('amount')))}', style: TextStyle(fontSize: 11, color: p.textFaint)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(context.t('صندوق الطوارئ'), style: TextStyle(color: p.textMuted))),
          Text(
            g['emergencyFundTarget'] == null ? context.t('غير محدد') : '${moneyLabel(context, Money.parse(g.text('emergencySaved', '0')))} / ${moneyLabel(context, Money.parse('${g['emergencyFundTarget']}'))}',
            style: TextStyle(fontWeight: FontWeight.w800, color: g['emergencyFundTarget'] == null ? p.textFaint : p.textStrong),
          ),
        ]),
        if (g['emergencyPercent'] != null) ...[const SizedBox(height: 6), JourneyBar(value: g['emergencyPercent'] as num, height: 6)],
      ]),
    );
  }
}

class _MonthlyReviewCard extends StatelessWidget {
  const _MonthlyReviewCard({required this.o});

  final ProgressOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = DateTime.now();
    final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final done = o.reviewedMonths.contains(key);
    final label = context.t('أنهيت مراجعة {0}', [context.monthLabel(now.year, now.month)]);
    return _Card(
      title: context.t('المراجعة الشهرية'),
      icon: LucideIcons.clipboardCheck,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('راجع التقرير الشهري والميزانية والتزاماتك القادمة، ثم سجّل أنك أنهيت المراجعة.'), style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)),
        const SizedBox(height: 10),
        if (done)
          Row(children: [Icon(LucideIcons.calendarCheck2, size: 16, color: p.brandText), const SizedBox(width: 6), Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: p.brandText))])
        else
          PrimaryButton(label: label, icon: LucideIcons.calendarCheck2, height: 44, onPressed: () => runAction(context, () => Repos.of(context).parity.progress.completeReview(now.year, now.month), 'تم تسجيل مراجعة الشهر')),
      ]),
    );
  }
}

/// An achievement: rarity, progress or when it was unlocked (web AchievementCard).
class AchievementCard extends StatelessWidget {
  const AchievementCard({super.key, required this.a});

  final Json a;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final open = a['unlockedAt'] != null;
    final (bg, fg, ring) = rarityColors(context, a.text('rarity'));
    final target = a.intOr('target', 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: open ? ring : p.cardBorder, width: open ? 1.4 : 1)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: open ? bg : p.neutralSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(open ? journeyIcon(a.text('icon')) : LucideIcons.lock, size: open ? 24 : 20, color: open ? fg : p.textFaint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(context.t(a.text('name')), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: open ? p.textStrong : p.textMuted)),
                RarityChip(rarity: a.text('rarity')),
              ]),
              const SizedBox(height: 2),
              Text(context.t(a.text('description')), style: TextStyle(fontSize: 13, height: 1.5, color: p.textMuted)),
              const SizedBox(height: 6),
              if (open)
                Text(context.t('فُتح {0} · +{1} نقطة', [context.longDate(parseDay(a.text('unlockedAt').substring(0, 10))), context.count(a.intOr('xp'))]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.brandText))
              else ...[
                JourneyBar(value: target == 0 ? 0 : a.intOr('progress') * 100 / target, tone: BarTone.muted, height: 6),
                const SizedBox(height: 4),
                Text(context.t('مقفل · {0} / {1} · +{2} نقطة عند الفتح', [context.count(a.intOr('progress')), context.count(target), context.count(a.intOr('xp'))]), style: TextStyle(fontSize: 11, color: p.textMuted)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Achievements extends StatefulWidget {
  const _Achievements({required this.items});

  final List<Json> items;

  @override
  State<_Achievements> createState() => _AchievementsState();
}

class _AchievementsState extends State<_Achievements> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = widget.items;
    final sorted = [...items]..sort((x, y) {
        final u = (y['unlockedAt'] != null ? 1 : 0).compareTo(x['unlockedAt'] != null ? 1 : 0);
        return u != 0 ? u : rarityOrder.indexOf(x.text('rarity')).compareTo(rarityOrder.indexOf(y.text('rarity')));
      });
    final list = [for (final a in sorted) if (_filter == 'all' || (_filter == 'unlocked') == (a['unlockedAt'] != null)) a];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<String>(options: [('all', context.t('الكل')), ('unlocked', context.t('المفتوحة')), ('locked', context.t('المتبقية'))], value: _filter, onChanged: (v) => setState(() => _filter = v)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(context.t('الندرة تعكس صعوبة السلوك:'), style: TextStyle(fontSize: 11, color: p.textMuted)),
        for (final r in rarityOrder) RarityChip(rarity: r),
      ]),
      for (final cat in _achievementCategories.entries)
        if (list.any((a) => a.text('category') == cat.key)) ...[
          const SizedBox(height: 12),
          Row(children: [
            Text(context.t(cat.value), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p.textStrong)),
            const SizedBox(width: 8),
            Text(
              '${items.where((a) => a.text('category') == cat.key && a['unlockedAt'] != null).length}/${items.where((a) => a.text('category') == cat.key).length}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textFaint),
            ),
          ]),
          const SizedBox(height: 8),
          for (final a in list.where((a) => a.text('category') == cat.key)) AchievementCard(a: a),
        ],
    ]);
  }
}

class _Leaderboard extends StatefulWidget {
  const _Leaderboard();

  @override
  State<_Leaderboard> createState() => _LeaderboardState();
}

class _LeaderboardState extends State<_Leaderboard> {
  String _scope = 'league';
  Json? _data;
  String? _error;
  static const _medals = ['🥇', '🥈', '🥉'];
  static const _leagues = {'bronze': 'البرونزي', 'silver': 'الفضي', 'gold': 'الذهبي', 'diamond': 'الماسي'};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => (_data = null, _error = null));
    try {
      final j = await Repos.of(context).parity.progress.leaderboard(scope: _scope);
      if (mounted) setState(() => _data = j);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _row(BuildContext context, Json e) {
    final p = context.palette;
    final rank = e.intOr('rank');
    final name = e.text('name');
    return Container(
      decoration: BoxDecoration(color: e.flag('isMe') ? p.brandSoft.withValues(alpha: 0.6) : null, borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(children: [
        SizedBox(width: 32, child: Text(rank >= 1 && rank <= 3 ? _medals[rank - 1] : '#$rank', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, color: p.textMuted))),
        // The member's photo (web: MemberPhoto by avatarKey), else the initial or a person.
        MemberPhoto(
          path: MemberPhoto.member(e.str('avatarKey')),
          size: 32,
          fallback: CircleAvatar(
            radius: 16,
            backgroundColor: e.flag('anonymous') ? p.neutralSoft : p.brandSoft,
            child: e.flag('anonymous') || name.isEmpty
                ? Icon(LucideIcons.userRound, size: 14, color: p.textFaint)
                : Text(name.characters.first, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.brandText)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name + (e.flag('isMe') ? ' ${context.t('(أنت)')}' : ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textStrong)),
            Text(context.t('المستوى {0} · {1}', [e.intOr('level'), context.t(e.text('title'))]), style: TextStyle(fontSize: 11, color: p.textMuted)),
          ]),
        ),
        if (_scope == 'all') ...[LeagueBadge(league: e.text('league'), label: context.t(_leagues[e.text('league')] ?? '')), const SizedBox(width: 6)],
        Text(context.count(e.intOr('xp')), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final j = _data;
    final me = j?['me'] as Json?;
    final entries = j?.list('entries') ?? const <Json>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<String>(
        options: [('league', context.t('دوريّي')), ('all', context.t('الجميع'))],
        value: _scope,
        onChanged: (v) {
          _scope = v;
          _load();
        },
      ),
      const SizedBox(height: 10),
      _Card(
        title: j == null ? context.t('لوحة المتصدرين') : context.t('لوحة متصدري {0}', [context.t(j.text('periodLabel'))]),
        subtitle: context.t('الترتيب بنقاط الخبرة المكتسبة هذا الشهر — لا تُعرض أي أرقام مالية'),
        child: _error != null
            ? InfoCard(text: context.t(_error!), icon: LucideIcons.circleAlert, tone: p.expense)
            : j == null
                ? const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                : entries.isEmpty
                    ? EmptyCard(icon: LucideIcons.users, title: context.t('لا أحد في اللوحة بعد هذا الشهر'), text: context.t('اكسب نقاط خبرة هذا الشهر لتظهر هنا.'))
                    : Column(children: [
                        for (final e in entries) _row(context, e),
                        if (me != null && me.intOr('rank') > 20) _row(context, {...me, 'name': context.t('أنت'), 'isMe': true}),
                      ]),
      ),
      _Card(
        title: context.t('اسمك في اللوحة'),
        icon: LucideIcons.shieldCheck,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('يظهر الجميع في لوحة المتصدرين بأسمائهم.'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textStrong)),
          const SizedBox(height: 4),
          Text(context.t('يُعرض اسم العرض من الحساب، أو الاسم الأول إن لم يكن لديك اسم عرض.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
          Text(context.t('لا يرى أحد بريدك أو محافظك أو أي رقم مالي — فقط الاسم ونقاط الخبرة والمستوى والدوري.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
        ]),
      ),
      _Card(
        title: context.t('كيف تعمل الدوريات'),
        icon: LucideIcons.users,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, runSpacing: 6, children: [for (final l in _leagues.entries) LeagueBadge(league: l.key, label: context.t(l.value))]),
          const SizedBox(height: 8),
          Text(context.t('منافسة شهرية بنقاط الخبرة المكتسبة خلال الشهر فقط، لا بإجمالي نقاطك ولا بأموالك.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
          Text(
            context.t('في نهاية الشهر يصعد أفضل {0}% في كل دوري (بحد أدنى {1} نقطة في البرونزي، {2} في الفضي، {3} في الذهبي)، ويهبط آخر {4}%، ومن لم يكسب نقاطاً طوال الشهر.', [20, 300, 600, context.count(1000), 20]),
            style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
          ),
        ]),
      ),
    ]);
  }
}

class _XpHistory extends StatefulWidget {
  const _XpHistory();

  @override
  State<_XpHistory> createState() => _XpHistoryState();
}

class _XpHistoryState extends State<_XpHistory> {
  String? _category;
  final List<Json> _items = [];
  int? _next;
  int _total = 0;
  bool _loading = true;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _more = true;
      }
      _error = null;
    });
    try {
      final page = await Repos.of(context).parity.progress.xp(category: _category, before: reset ? null : _next);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll(page.list('items'));
        _next = page.intOrNull('nextCursor');
        _total = page.intOr('totalXp');
      });
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _more = false;
        });
      }
    }
  }

  void _pick(String? c) {
    _category = c;
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoicePill(label: context.t('كل الفئات'), selected: _category == null, onTap: () => _pick(null))),
          for (final c in _xpCategories.entries) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoicePill(label: context.t(c.value), selected: _category == c.key, onTap: () => _pick(c.key))),
        ]),
      ),
      const SizedBox(height: 10),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${context.t('الإجمالي:')} '),
          TextSpan(text: context.count(_total), style: TextStyle(fontWeight: FontWeight.w900, color: p.textStrong)),
          TextSpan(text: ' ${context.t('نقطة')}'),
        ]),
        style: TextStyle(fontSize: 13, color: p.textMuted),
      ),
      const SizedBox(height: 8),
      if (_loading)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else if (_error != null)
        InfoCard(text: context.t(_error!), icon: LucideIcons.circleAlert, tone: p.expense)
      else if (_items.isEmpty)
        EmptyCard(icon: LucideIcons.sparkles, title: context.t('لا توجد نقاط مطابقة'), text: context.t('سجّل دخلاً أو مصروفاً أو أكمل تحدياً لتبدأ رحلتك.'))
      else
        GlassSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final e in _items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  SizedBox(width: 58, child: Text('+${context.count(e.intOr('xp'))}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p.brandText))),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t(e.text('label')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                      Text(context.t(_xpCategories[e.text('category')] ?? e.text('category')), style: TextStyle(fontSize: 11, color: p.textMuted)),
                    ]),
                  ),
                  Text(context.longDate(parseDay(e.text('day'))), style: TextStyle(fontSize: 12, color: p.textMuted)),
                ]),
              ),
          ]),
        ),
      if (_next != null && !_loading)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Center(child: TextButton(onPressed: _more ? null : () => _load(), child: Text(context.t(_more ? 'جارٍ التحميل…' : 'عرض المزيد')))),
        ),
    ]);
  }
}

class _HowToEarn extends StatelessWidget {
  const _HowToEarn({required this.rules});

  final List<Json> rules;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    String scope(Json r) {
      if (r['monthlyCap'] != null) return context.t('حتى {0} مرة شهرياً', [r['monthlyCap'] as Object]);
      if (r['dailyCap'] != null) return context.t('مرة يومياً');
      return context.t(const {'once': 'مرة واحدة', 'daily': 'مرة يومياً', 'weekly': 'مرة أسبوعياً', 'monthly': 'مرة شهرياً', 'period': 'لكل مرة'}[r.text('scope')] ?? '');
    }

    return _Card(
      title: context.t('كيف تكسب النقاط'),
      subtitle: context.t('نكافئ السلوك المالي الجيد — التسجيل والتخطيط والاستمرارية — لا حجم أموالك'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in rules)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.divider))),
            child: Row(children: [
              Expanded(child: Text(context.t(r.text('label')), style: TextStyle(fontSize: 13, color: p.text))),
              Text('+${context.count(r.intOr('xp'))}', style: TextStyle(fontWeight: FontWeight.w900, color: p.brandText)),
              const SizedBox(width: 6),
              Text(scope(r), style: TextStyle(fontSize: 11, color: p.textMuted)),
            ]),
          ),
        const SizedBox(height: 8),
        Text(
          context.t('المعاملات (دخل ومصروفات وتحويلات) تكسب نقاطاً لأول 20 عملية في الشهر. الحذف لا يعيد الرصيد، وإعادة الإنشاء لا تتجاوز الحد. ندرة الإنجازات تعكس صعوبة السلوك لا الثروة.'),
          style: TextStyle(fontSize: 11, height: 1.5, color: p.textMuted),
        ),
      ]),
    );
  }
}
