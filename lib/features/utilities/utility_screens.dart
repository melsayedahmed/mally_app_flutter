import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart' as nav;
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/more/more_repositories.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../parity/parity_kit.dart';
import '../planning/common.dart';
import '../wealth/kit.dart';

// ---------------------------------------------------------------- activity log

/// «سجل النشاط» (web ActivityPage): what was added, changed or deleted, and
/// the account's security events (sign-ins, password, sessions), newest
/// first — by type and kind, page by page. Read only.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  String? _action;
  String? _subject;
  final _entries = <ActivityEntry>[];
  String? _next;
  bool _loading = false;
  WriteFailure? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load(reset: true);
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() => (_loading = true, _error = null));
    try {
      final page = await Repos.of(context).parity.workspace.activity(subject: _subject, action: _action, cursor: reset ? null : _next);
      if (!mounted) return;
      setState(() {
        if (reset) _entries.clear();
        _entries.addAll(page.entries);
        _next = page.next;
        _loading = false;
      });
    } on WriteFailure catch (e) {
      if (mounted) setState(() => (_error = e, _loading = false));
    } catch (e) {
      // An answer the app can't read: say so instead of loading forever.
      if (mounted) setState(() => (_error = const WriteFailure(message: 'حدث خطأ غير متوقع'), _loading = false));
    }
  }

  void _filter({String? action, String? subject}) {
    setState(() => (_action = action, _subject = subject));
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final byDay = <DateTime, List<ActivityEntry>>{};
    for (final e in _entries) {
      byDay.putIfAbsent(DateTime(e.at.year, e.at.month, e.at.day), () => []).add(e);
    }
    return PlanningScaffold(
      title: context.t('سجل النشاط'),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              ChoicePill(label: context.t('الكل'), selected: _action == null, onTap: () => _filter(subject: _subject)),
              for (final a in activityActionLabels.entries) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: context.t(a.value), selected: _action == a.key, onTap: () => _filter(action: a.key, subject: _subject))),
            ]),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              ChoicePill(label: context.t('كل الأنواع'), selected: _subject == null, onTap: () => _filter(action: _action)),
              for (final s in activitySubjectLabels.entries) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: context.t(s.value), selected: _subject == s.key, onTap: () => _filter(action: _action, subject: s.key))),
            ]),
          ),
          if (_error != null && _entries.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 12), child: EmptyCard(icon: LucideIcons.cloudOff, title: context.t('تعذر تحميل البيانات'), text: context.t(_error!.message), action: PrimaryButton(label: context.t('إعادة المحاولة'), onPressed: () => _load(reset: true))))
          else if (_entries.isEmpty && !_loading)
            Padding(padding: const EdgeInsets.only(top: 12), child: EmptyCard(icon: LucideIcons.history, title: context.t('لا يوجد نشاط مطابق')))
          else ...[
            for (final e in byDay.entries) ...[
              Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(context.dayHeading(e.key, DateTime.now()), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.textMuted))),
              GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final x in e.value) _ActivityRow(e: x)])),
            ],
            if (_next != null) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton(onPressed: _loading ? null : () => _load(), child: Text(context.t('عرض المزيد')))),
          ],
          if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ]),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.e});

  final ActivityEntry e;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final security = e.action == 'security';
    final subject = context.t(activitySubjectLabels[e.subject] ?? e.subject);
    final title = security ? context.t(activityEventLabels[e.event] ?? e.event ?? 'أمان الحساب') : context.t(activityEntryTexts[e.action] ?? '{0}', [subject]);
    final (icon, bg, fg) = switch (e.action) {
      'created' => (LucideIcons.plus, p.incomeSoft, p.income),
      'deleted' => (LucideIcons.trash2, p.expenseSoft, p.expense),
      'security' => (LucideIcons.shieldCheck, p.brandSoft, p.brandText),
      _ => (LucideIcons.pencil, p.neutralSoft, p.textMuted),
    };
    final time = '${e.at.hour.toString().padLeft(2, '0')}:${e.at.minute.toString().padLeft(2, '0')}';
    final url = e.url;
    return InkWell(
      onTap: url == null || e.action == 'deleted' ? null : () => nav.openLink(context, url),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          IconTile(icon: icon, background: bg, foreground: fg, size: 36, iconSize: 17),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
              Text([if (e.label != null) e.label!, if (security && e.device != null) e.device!, time].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textFaint)),
            ]),
          ),
          if (e.amount != null) Text(moneyLabel(context, e.amount!, currency: e.currency ?? 'EGP'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textMuted)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- what's new

/// «آخر التحديثات» (web UpdatesPage): what changed in Mally, in your
/// language when the team wrote it; opening the page marks them read.
class UpdatesScreen extends StatelessWidget {
  const UpdatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.workspace;
    return PlanningScaffold(
      title: context.t('آخر التحديثات'),
      body: ServerView<({List<AppUpdate> updates, int unread})>(
        load: () async {
          final r = await repo.updates();
          if (r.unread > 0) await repo.markUpdatesSeen();
          return r;
        },
        builder: (context, r, _) {
          final p = context.palette;
          if (r.updates.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.megaphone, title: context.t('لا توجد تحديثات منشورة بعد'))]);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            for (final u in r.updates) ...[
              GlassSurface(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    ToneBadge(label: context.t(updateCategoryLabels[u.category] ?? u.category), tone: switch (u.category) { 'feature' => Tone.brand, 'fix' => Tone.warn, 'security' => Tone.bad, 'financial' => Tone.good, _ => Tone.neutral }),
                    if (u.version != null) ...[const SizedBox(width: 6), Text('v${u.version}', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: p.textFaint))],
                    const Spacer(),
                    if (u.unread) ToneBadge(label: context.t('جديد'), tone: Tone.brand),
                  ]),
                  const SizedBox(height: 8),
                  Text(u.localized(context.isEnglish).title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                  const SizedBox(height: 4),
                  Text(u.localized(context.isEnglish).body, style: TextStyle(fontSize: 13, height: 1.65, color: p.text)),
                  const SizedBox(height: 8),
                  Text(context.longDate(u.publishedAt) + (u.editedAt != null ? ' · ${context.t('معدَّل')}' : ''), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                ]),
              ),
              const SizedBox(height: 10),
            ],
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- help center & guide

/// A text in both languages (the web's help and guide content).
typedef Bi = ({String ar, String en});

Bi _bi(Object? j) {
  final m = j as Map<String, dynamic>;
  return (ar: m['ar'] as String, en: (m['en'] as String?) ?? m['ar'] as String);
}

extension on BuildContext {
  String bi(Bi v) => isEnglish ? v.en : v.ar;
}

class HelpTopic {
  const HelpTopic({required this.icon, required this.to, required this.title, required this.points});
  final String icon;
  final String to;
  final Bi title;
  final List<Bi> points;
}

class GuideWorkflow {
  const GuideWorkflow({required this.title, required this.steps});
  final Bi title;
  final List<Bi> steps;
}

class GuideTopic {
  const GuideTopic({required this.id, required this.category, required this.routes, required this.title, required this.summary, required this.purpose, required this.elements, required this.workflows, required this.rules, required this.cautions, required this.related, required this.keywords});
  factory GuideTopic.fromJson(Map<String, dynamic> j) => GuideTopic(
        id: j['id'] as String,
        category: j['category'] as String,
        routes: [for (final r in j['routes'] as List) r as String],
        title: _bi(j['title']),
        summary: _bi(j['summary']),
        purpose: _bi(j['purpose']),
        elements: [for (final e in j['elements'] as List) _bi(e)],
        workflows: [for (final w in j['workflows'] as List) GuideWorkflow(title: _bi((w as Map)['title']), steps: [for (final s in w['steps'] as List) _bi(s)])],
        rules: [for (final e in j['rules'] as List) _bi(e)],
        cautions: [for (final e in j['cautions'] as List) _bi(e)],
        related: [for (final r in j['related'] as List) r as String],
        keywords: j['keywords'] == null ? null : _bi(j['keywords']),
      );
  final String id;
  final String category;
  final List<String> routes;
  final Bi title;
  final Bi summary;
  final Bi purpose;
  final List<Bi> elements;
  final List<GuideWorkflow> workflows;
  final List<Bi> rules;
  final List<Bi> cautions;
  final List<String> related;
  final Bi? keywords;
}

class Guide {
  const Guide({required this.categories, required this.topics});
  final List<({String id, Bi title, Bi summary})> categories;
  final List<GuideTopic> topics;

  static Future<Guide>? _cached;

  /// The bundled guide (assets/guide.json, generated from the web's features/guide).
  static Future<Guide> load([AssetBundle? bundle]) => _cached ??= () async {
        final j = jsonDecode(await (bundle ?? rootBundle).loadString('assets/guide.json')) as Map<String, dynamic>;
        return Guide(
          categories: [for (final c in j['categories'] as List) (id: (c as Map)['id'] as String, title: _bi(c['title']), summary: _bi(c['summary']))],
          topics: [for (final t in j['topics'] as List) GuideTopic.fromJson(t as Map<String, dynamic>)],
        );
      }();

  /// Letters Arabic spells several ways, and diacritics, don't affect a match (web normalizeSearch).
  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ً-ٰٟـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Topics matching every word, title matches first (web searchTopics).
  List<GuideTopic> search(String query, bool english) {
    final words = normalize(query).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    String l(Bi b) => english ? b.en : b.ar;
    final scored = <(GuideTopic, int)>[];
    for (final t in topics) {
      final title = normalize(l(t.title));
      final body = normalize([l(t.summary), l(t.purpose), if (t.keywords != null) '${t.keywords!.ar} ${t.keywords!.en}', ...t.elements.map(l), for (final w in t.workflows) ...[l(w.title), ...w.steps.map(l)]].join(' '));
      if (!words.every((w) => title.contains(w) || body.contains(w))) continue;
      scored.add((t, words.where(title.contains).length));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final s in scored) s.$1];
  }
}

Future<({Bi intro, List<HelpTopic> topics})> _loadHelp() async {
  final j = jsonDecode(await rootBundle.loadString('assets/help.json')) as Map<String, dynamic>;
  return (
    intro: _bi(j['intro']),
    topics: [for (final t in j['topics'] as List) HelpTopic(icon: (t as Map)['icon'] as String, to: t['to'] as String, title: _bi(t['title']), points: [for (final p in t['points'] as List) _bi(p)])],
  );
}

const _helpIcons = <String, IconData>{
  'Wallet': LucideIcons.wallet,
  'TrendingUp': LucideIcons.trendingUp,
  'Receipt': LucideIcons.receipt,
  'ArrowLeftRight': LucideIcons.arrowLeftRight,
  'HandCoins': LucideIcons.handCoins,
  'Landmark': LucideIcons.landmark,
  'Users': LucideIcons.users,
  'PiggyBank': LucideIcons.piggyBank,
  'Target': LucideIcons.target,
  'CreditCard': LucideIcons.creditCard,
  'CalendarClock': LucideIcons.calendarClock,
  'Coins': LucideIcons.coins,
  'ScrollText': LucideIcons.scrollText,
  'HandHeart': LucideIcons.handHeart,
  'ChartColumn': LucideIcons.chartColumn,
  'ShieldCheck': LucideIcons.shieldCheck,
};

/// «المساعدة» (from «المزيد»): the user guide and how the numbers are calculated on one page, a tab each ([numbers]:
/// open on the second — the website's /help). Each tab is the page it was.
class HelpHubScreen extends StatefulWidget {
  const HelpHubScreen({super.key, this.numbers = false});

  final bool numbers;

  @override
  State<HelpHubScreen> createState() => _HelpHubScreenState();
}

class _HelpHubScreenState extends State<HelpHubScreen> {
  late bool _numbers = widget.numbers;

  @override
  Widget build(BuildContext context) {
    return PlanningScaffold(
      title: context.t('المساعدة'),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Segmented<bool>(
            options: [(false, context.t('دليل الاستخدام')), (true, context.t('كيف تُحسب الأرقام'))],
            value: _numbers,
            onChanged: (v) => setState(() => _numbers = v),
          ),
        ),
      ),
      body: EmbeddedPage(child: _numbers ? const HelpScreen(key: ValueKey('numbers')) : const GuideScreen(key: ValueKey('guide'))),
    );
  }
}

/// «مركز المساعدة» (web HelpPage): how Mally calculates each part — the
/// rules the engine follows — with a way into the full guide.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('مركز المساعدة'),
      body: FutureBuilder(
        future: _loadHelp(),
        builder: (context, snap) {
          final h = snap.data;
          if (h == null) return const Center(child: CircularProgressIndicator());
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            InfoCard(text: context.bi(h.intro), icon: LucideIcons.shieldCheck, tone: p.brandText),
            // As a tab of «المساعدة», the guide is the tab beside it.
            if (!EmbeddedPage.of(context)) ...[
              const SizedBox(height: 10),
              GlassSurface(
                child: NavRow(icon: LucideIcons.bookOpen, label: context.t('دليل الاستخدام'), hint: context.t('شرح لكل صفحة مع خطوات المهام المهمة.'), onTap: () => pushPage(context, const GuideScreen())),
              ),
            ],
            for (final t in h.topics) ...[
              const SizedBox(height: 10),
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  InkWell(
                    onTap: () => nav.openLink(context, t.to),
                    child: Row(children: [
                      Icon(_helpIcons[t.icon] ?? LucideIcons.circleHelp, size: 18, color: p.brandText),
                      const SizedBox(width: 8),
                      Expanded(child: Text(context.bi(t.title), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
                      DirectionalIcon(LucideIcons.chevronRight, size: 16, color: p.textFaint),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  for (final pt in t.points) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• ${context.bi(pt)}', style: TextStyle(fontSize: 12.5, height: 1.65, color: p.text))),
                ]),
              ),
            ],
          ]);
        },
      ),
    );
  }
}

/// «دليل الاستخدام» (web GuidePage): every page explained — what it is for,
/// what is on it, step-by-step tasks, the rules and cautions — by category,
/// with search.
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key, this.topicId});

  final String? topicId;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  final _query = TextEditingController();
  late final _guide = Guide.load();

  @override
  void initState() {
    super.initState();
    if (widget.topicId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final g = await _guide;
        final t = g.topics.where((t) => t.id == widget.topicId).firstOrNull;
        if (t != null && mounted) pushPage(context, GuideTopicScreen(topic: t, guide: g));
      });
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('دليل الاستخدام'),
      body: FutureBuilder<Guide>(
        future: _guide,
        builder: (context, snap) {
          final g = snap.data;
          if (g == null) return const Center(child: CircularProgressIndicator());
          final hits = g.search(_query.text, context.isEnglish);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            MallyTextField(label: context.t('ابحث في الدليل'), controller: _query, icon: LucideIcons.search, onChanged: (_) => setState(() {})),
            if (_query.text.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              if (hits.isEmpty) EmptyCard(icon: LucideIcons.searchX, title: context.t('لا توجد نتائج'))
              else GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final t in hits) _TopicRow(t: t, guide: g)])),
            ] else
              for (final c in g.categories) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 2),
                  child: Text(context.bi(c.title), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(context.bi(c.summary), style: TextStyle(fontSize: 12, color: p.textFaint))),
                GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final t in g.topics.where((t) => t.category == c.id)) _TopicRow(t: t, guide: g)])),
              ],
          ]);
        },
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.t, required this.guide});

  final GuideTopic t;
  final Guide guide;

  @override
  Widget build(BuildContext context) => NavRow(icon: LucideIcons.bookOpen, label: context.bi(t.title), hint: context.bi(t.summary), onTap: () => pushPage(context, GuideTopicScreen(topic: t, guide: guide)));
}

class GuideTopicScreen extends StatelessWidget {
  const GuideTopicScreen({super.key, required this.topic, required this.guide});

  final GuideTopic topic;
  final Guide guide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = topic;
    Widget list(String title, List<Bi> items, {Color? color}) => items.isEmpty
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PageHeading(context.t(title)),
            GlassSurface(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final i in items) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('• ${context.bi(i)}', style: TextStyle(fontSize: 13, height: 1.65, color: color ?? p.text))),
              ]),
            ),
          ]);
    final related = [for (final id in t.related) ...guide.topics.where((x) => x.id == id)];
    final route = t.routes.where((r) => !r.contains(':')).firstOrNull;
    return PlanningScaffold(
      title: context.bi(t.title),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Text(context.bi(t.summary), style: TextStyle(fontSize: 14.5, height: 1.6, fontWeight: FontWeight.w700, color: p.textStrong)),
        const SizedBox(height: 8),
        Text(context.bi(t.purpose), style: TextStyle(fontSize: 13, height: 1.7, color: p.text)),
        const SizedBox(height: 14),
        GuideShot(topicId: t.id, alt: context.bi(t.title)),
        if (route != null && nav.moduleLinks.keys.any((k) => route == k || route.startsWith('$k/')))
          Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: () => nav.openLink(context, route), icon: const Icon(LucideIcons.arrowUpRight, size: 16), label: Text(context.t('افتح الصفحة')))),
        list('ما في الصفحة', t.elements),
        for (final w in t.workflows) ...[
          PageHeading(context.bi(w.title)),
          GlassSurface(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < w.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: 22, height: 22, alignment: Alignment.center, decoration: BoxDecoration(color: p.brandSoft, shape: BoxShape.circle), child: Text('${i + 1}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.brandText))),
                    const SizedBox(width: 10),
                    Expanded(child: Text(context.bi(w.steps[i]), style: TextStyle(fontSize: 13, height: 1.6, color: p.text))),
                  ]),
                ),
            ]),
          ),
        ],
        list('القواعد', t.rules),
        list('تنبيهات', t.cautions, color: p.warning),
        if (related.isNotEmpty) ...[
          PageHeading(context.t('موضوعات ذات صلة')),
          GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final r in related) _TopicRow(t: r, guide: guide)])),
        ],
      ]),
    );
  }
}

/// The topic's screenshot in a phone frame, in the reader's language; tap to see it full screen and zoom. Taken
/// from this app on the web guide's demo accounts (store/tool/guide_shots_test.dart writes assets/guide/{ar,en},
/// copied to the web's public/guide/shots/{ar,en}/mobile). Loaded from the website when a topic is opened, not
/// bundled: the 150 pictures were 12 MB of every install. Public pictures of demo data only — never the user's.
class GuideShot extends StatelessWidget {
  const GuideShot({super.key, required this.topicId, required this.alt});

  final String topicId;
  final String alt;

  /// The website's copy (the same site in every build: the pictures are public and the local API has none).
  static String urlFor(String topicId, {required bool english}) => 'https://mally-finance.com/guide/shots/${english ? 'en' : 'ar'}/mobile/$topicId.jpg';

  String _path(BuildContext context) => urlFor(topicId, english: context.isEnglish);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final path = _path(context);
    return Center(
      child: Semantics(
        image: true,
        label: alt,
        child: GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => _ShotViewer(path: path, alt: alt))),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 260),
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: p.isDark ? const Color(0xFF0B0D10) : const Color(0xFF14171C),
              borderRadius: BorderRadius.circular(30),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 780 / 1688,
                child: Image.network(
                  path,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 600,
                  loadingBuilder: (context, child, progress) => progress == null ? child : ColoredBox(color: p.neutralSoft, child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  errorBuilder: (context, _, _) => ColoredBox(
                    color: p.neutralSoft,
                    child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(context.t('لا توجد صورة لهذه الصفحة بعد'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.textMuted)))),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShotViewer extends StatelessWidget {
  const _ShotViewer({required this.path, required this.alt});

  final String path;
  final String alt;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(alt, style: const TextStyle(fontSize: 16))),
        body: InteractiveViewer(minScale: 1, maxScale: 4, child: Center(child: Image.network(path, fit: BoxFit.contain, semanticLabel: alt))),
      );
}
