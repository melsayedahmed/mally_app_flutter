import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../extras/freelance_payments.dart';
import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/freelance/freelance_repository.dart';
import '../../data/transactions/transaction_models.dart' show RefOption;
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../parity/parity_kit.dart';
import '../payday/payday_forms.dart' show OptionalDateChoice, PickDate;
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../wealth/kit.dart';

Tone _obligationTone(String s) => switch (s) { 'paid' => Tone.good, 'overdue' => Tone.bad, 'due' || 'partially_paid' => Tone.warn, 'cancelled' => Tone.neutral, _ => Tone.brand };
Tone _projectTone(String s) => switch (s) { 'completed' => Tone.good, 'active' => Tone.brand, 'on_hold' => Tone.warn, 'cancelled' => Tone.neutral, _ => Tone.neutral };

/// «العمل الحر» (web FreelancePage): what clients agreed to, what is due and
/// overdue, what was collected (to a wallet = income; without a wallet = only
/// recorded), deadlines and recent activity — then projects and clients.
class FreelanceScreen extends StatefulWidget {
  const FreelanceScreen({super.key, this.initialTab = 0});

  /// 0 overview, 1 projects, 2 clients, 3 payments.
  final int initialTab;

  @override
  State<FreelanceScreen> createState() => _FreelanceScreenState();
}

class _FreelanceScreenState extends State<FreelanceScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.freelance;
    return PlanningScaffold(
      title: context.t('العمل الحر'),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(LucideIcons.plus),
          tooltip: context.t('إضافة'),
          onSelected: (v) => openForm(context, v == 'client' ? const ClientFormScreen() : const ProjectFormScreen()),
          itemBuilder: (_) => [PopupMenuItem(value: 'project', child: Text(context.t('مشروع جديد'))), PopupMenuItem(value: 'client', child: Text(context.t('عميل جديد')))],
        ),
        IconButton(tooltip: context.t('الوسوم'), icon: const Icon(LucideIcons.tags), onPressed: () => pushPage(context, const FreelanceTagsScreen())),
      ],
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: Segmented<int>(
            options: [(0, context.t('نظرة عامة')), (1, context.t('المشاريع')), (2, context.t('العملاء')), (3, context.t('الدفعات'))],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
        ),
        Expanded(
          child: switch (_tab) {
            0 => ServerView<FreelanceOverview>(load: repo.overview, builder: (context, o, _) => _Overview(o: o)),
            1 => ServerView<List<FreelanceProject>>(load: repo.projects, builder: (context, list, _) => _ProjectsList(projects: list)),
            2 => ServerView<List<FreelanceClient>>(load: repo.clients, builder: (context, list, _) => _ClientsList(clients: list)),
            _ => const FreelancePaymentsView(),
          },
        ),
      ]),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.o});

  final FreelanceOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final k = o.kpis;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      StatGrid(children: [
        StatTile(label: context.t('قيمة التعاقدات'), hint: context.t('ليست دخلاً'), child: SignedMoney(k.contractValue)),
        StatTile(label: context.t('المحصَّل'), hint: context.t('منه {0} لمحفظة', [moneyLabel(context, k.collectedToWallet)]), child: SignedMoney(k.collected)),
        StatTile(label: context.t('المتبقي للتحصيل'), child: SignedMoney(k.outstanding)),
        StatTile(label: context.t('متأخر'), hint: context.t('{0} دفعة', [o.overdueCount]), child: SignedMoney(k.overdue, style: TextStyle(color: k.overdue.isPositive ? p.expense : null))),
        StatTile(label: context.t('مشاريع نشطة'), child: Text(context.count(o.activeProjects))),
        if (k.unscheduled != null) StatTile(label: context.t('غير مجدول'), hint: context.t('من قيمة التعاقد'), child: SignedMoney(k.unscheduled!)),
      ]),
      if (o.overdue.isNotEmpty) ...[PageHeading(context.t('دفعات متأخرة')), _ObligationsCard(items: o.overdue, showProject: true)],
      if (o.upcoming.isNotEmpty) ...[PageHeading(context.t('دفعات قادمة')), _ObligationsCard(items: o.upcoming, showProject: true)],
      if (o.deadlines.isNotEmpty) ...[
        PageHeading(context.t('مواعيد تسليم قريبة')),
        GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final pr in o.deadlines) _ProjectRow(pr: pr)])),
      ],
      if (o.overdue.isEmpty && o.upcoming.isEmpty && o.deadlines.isEmpty && k.contractValue.isZero)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: EmptyCard(
            icon: LucideIcons.briefcase,
            title: context.t('ابدأ بعميل ومشروع'),
            text: context.t('سجّل ما اتفقت عليه مع العميل، ومواعيد الدفعات، وما حصّلته — وتابع المتأخر والمتبقي.'),
            action: PrimaryButton(label: context.t('عميل جديد'), icon: LucideIcons.userPlus, onPressed: () => openForm(context, const ClientFormScreen())),
          ),
        ),
      if (o.recent.isNotEmpty) ...[
        PageHeading(context.t('آخر النشاط')),
        FigureCard(children: [for (final e in o.recent.take(10)) FigureRow(label: context.t(freelanceEventLabels[e.kind] ?? e.kind), hint: e.projectName, value: Text(sinceLabel(context, e.at), style: TextStyle(fontSize: 12, color: p.textFaint)))]),
      ],
      FootNote(context.t('قيمة التعاقد ليست دخلاً. التحصيل إلى محفظة يُسجَّل دخلاً تحت مصدر الدخل الذي تختاره؛ والتحصيل بدون محفظة يُتابع هنا فقط.')),
    ]);
  }
}

class _ObligationsCard extends StatelessWidget {
  const _ObligationsCard({required this.items, this.showProject = false});

  final List<FreelanceObligation> items;
  final bool showProject;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FigureCard(children: [
      for (final o in items)
        InkWell(
          onTap: showProject ? () => pushPage(context, ProjectScreen(id: o.projectId)) : null,
          child: FigureRow(
            label: showProject ? '${o.description} · ${o.projectName}' : o.description,
            hint: [context.longDate(o.dueDate), context.t(freelanceObligationStatusLabels[o.status] ?? o.status), if (o.daysOverdue > 0) context.t('متأخرة {0} يوم', [o.daysOverdue])].join(' · '),
            value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              SignedMoney(o.remaining, style: TextStyle(color: o.status == 'overdue' ? p.expense : null)),
              if (o.collected.isPositive) Text(context.t('محصَّل {0}', [moneyLabel(context, o.collected)]), style: TextStyle(fontSize: 11, color: p.textFaint)),
            ]),
          ),
        ),
    ]);
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.pr});

  final FreelanceProject pr;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: () => pushPage(context, ProjectScreen(id: pr.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(pr.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            ToneBadge(label: context.t(freelanceProjectStatusLabels[pr.status] ?? pr.status), tone: _projectTone(pr.status)),
          ]),
          Text([pr.clientName, if (pr.deadline != null) context.t('التسليم {0}', [context.longDate(pr.deadline!)])].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
          const SizedBox(height: 6),
          if (pr.progress != null) UsageBar(fraction: pr.progress! / 100, color: p.brandText, height: 6),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Text(context.t('محصَّل {0} من {1}', [moneyLabel(context, pr.figures.collected), moneyLabel(context, pr.figures.contractValue)]), style: TextStyle(fontSize: 12, color: p.textMuted))),
            if (pr.figures.overdue.isPositive) Text(context.t('متأخر {0}', [moneyLabel(context, pr.figures.overdue)]), style: TextStyle(fontSize: 12, color: p.expense, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }
}

class _ProjectsList extends StatefulWidget {
  const _ProjectsList({required this.projects});

  final List<FreelanceProject> projects;

  @override
  State<_ProjectsList> createState() => _ProjectsListState();
}

class _ProjectsListState extends State<_ProjectsList> {
  String? _status;
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final list = widget.projects.where((x) => x.archived == _archived && (_status == null || x.status == _status)).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 40), children: [
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          ChoicePill(label: context.t('الكل'), selected: _status == null && !_archived, onTap: () => setState(() => (_status = null, _archived = false))),
          for (final s in freelanceProjectStatusLabels.entries) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: context.t(s.value), selected: _status == s.key && !_archived, onTap: () => setState(() => (_status = s.key, _archived = false)))),
          Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: ChoicePill(label: context.t('المؤرشفة'), selected: _archived, onTap: () => setState(() => (_status = null, _archived = true)))),
        ]),
      ),
      const SizedBox(height: 6),
      if (list.isEmpty)
        EmptyCard(icon: LucideIcons.folderOpen, title: context.t('لا توجد مشاريع'), action: _archived ? null : PrimaryButton(label: context.t('مشروع جديد'), icon: LucideIcons.plus, onPressed: () => openForm(context, const ProjectFormScreen())))
      else
        GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final pr in list) _ProjectRow(pr: pr)])),
    ]);
  }
}

class _ClientsList extends StatelessWidget {
  const _ClientsList({required this.clients});

  final List<FreelanceClient> clients;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (clients.isEmpty) {
      return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.users, title: context.t('لا يوجد عملاء'), action: PrimaryButton(label: context.t('عميل جديد'), icon: LucideIcons.userPlus, onPressed: () => openForm(context, const ClientFormScreen())))]);
    }
    final sorted = [...clients]..sort((a, b) => (a.archived ? 1 : 0) - (b.archived ? 1 : 0));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      GlassSurface(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (final c in sorted)
            NavRow(
              icon: c.archived ? LucideIcons.archive : LucideIcons.userRound,
              label: c.name,
              hint: [if (c.company != null) c.company!, context.t('{0} مشروع', [c.projectCount]), if (c.overdueCount > 0) context.t('{0} متأخرة', [c.overdueCount]), if (c.archived) context.t('مؤرشف')].join(' · '),
              value: moneyLabel(context, c.figures.outstanding),
              onTap: () => pushPage(context, ClientScreen(id: c.id)),
            ),
        ]),
      ),
      FootNote(context.t('الرقم بجانب العميل: المتبقي للتحصيل منه.')),
      if (p.isDark) const SizedBox.shrink(),
    ]);
  }
}

// ---------------------------------------------------------------- client

class ClientScreen extends StatelessWidget {
  const ClientScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.freelance;
    return PlanningScaffold(
      title: context.t('العميل'),
      body: ServerView<FreelanceClient>(
        load: () => repo.client(id),
        builder: (context, c, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            GlassSurface(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(c.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
                  PopupMenuButton<String>(
                    tooltip: context.t('إجراءات'),
                    onSelected: (v) async {
                      switch (v) {
                        case 'edit':
                          await openForm(context, ClientFormScreen(client: c));
                        case 'project':
                          await openForm(context, ProjectFormScreen(clientId: c.id));
                        case 'archive':
                          await runAction(context, () => repo.archiveClient(c.id, !c.archived), c.archived ? 'تمت الاستعادة' : 'تمت الأرشفة');
                        case 'delete':
                          await _deleteClient(context, c);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                      PopupMenuItem(value: 'project', child: Text(context.t('مشروع جديد'))),
                      PopupMenuItem(value: 'archive', child: Text(context.t(c.archived ? 'استعادة' : 'أرشفة'))),
                      PopupMenuItem(value: 'delete', child: Text(context.t('حذف العميل نهائياً'), style: TextStyle(color: p.expense))),
                    ],
                  ),
                ]),
                if (c.company != null) Text(c.company!, style: TextStyle(color: p.textMuted)),
                if (c.phone != null) Text(c.phone!, textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: TextStyle(color: p.textMuted)),
                if (c.email != null) Text(c.email!, textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: TextStyle(color: p.textMuted)),
                if (c.tags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 6, children: [for (final t in c.tags) ToneBadge(label: t.name, tone: Tone.neutral)])),
                if (c.notes != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c.notes!, style: TextStyle(fontSize: 12.5, color: p.text))),
              ]),
            ),
            const SizedBox(height: 10),
            StatGrid(children: [
              StatTile(label: context.t('قيمة التعاقدات'), child: SignedMoney(c.figures.contractValue)),
              StatTile(label: context.t('المحصَّل'), child: SignedMoney(c.figures.collected)),
              StatTile(label: context.t('المتبقي للتحصيل'), child: SignedMoney(c.figures.outstanding)),
              StatTile(label: context.t('متأخر'), child: SignedMoney(c.figures.overdue)),
            ]),
            PageHeading(context.t('المشاريع'), action: TextButton.icon(onPressed: () => openForm(context, ProjectFormScreen(clientId: c.id)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('مشروع')))),
            if (c.projects.isEmpty) Text(context.t('لا توجد مشاريع'), style: TextStyle(color: p.textMuted)) else GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final pr in c.projects) _ProjectRow(pr: pr)])),
          ]);
        },
      ),
    );
  }

  Future<void> _deleteClient(BuildContext context, FreelanceClient c) async {
    final repo = Repos.of(context).parity.freelance;
    final FreelanceDeletion d;
    try {
      d = await repo.clientDeletion(c.id);
    } on WriteFailure catch (e) {
      if (context.mounted) showProblem(context, context.t(e.message));
      return;
    }
    if (!context.mounted) return;
    final income = d.walletIncome.map((w) => '${w.wallet}: ${moneyLabel(context, w.amount, currency: w.currency)}').join('، ');
    final ok = await confirmAction(
      context,
      title: context.t('حذف العميل نهائياً'),
      message: context.t('يُحذف «{0}» مع {1} مشروع و{2} دفعة مستحقة و{3} تحصيل.', [c.name, d.projects, d.obligations, d.receipts]) + (income.isEmpty ? '' : '\n${context.t('ويُحذف الدخل المسجل في المحافظ: {0}', [income])}'),
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !context.mounted) return;
    if (await runAction(context, () => repo.deleteClient(c.id), 'تم الحذف') && context.mounted) Navigator.of(context).pop();
  }
}

class ClientFormScreen extends StatefulWidget {
  const ClientFormScreen({super.key, this.client});

  final FreelanceClient? client;

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> with FormStateKit {
  late final FreelanceClient? _c = widget.client;
  late final _name = TextEditingController(text: _c?.name ?? '');
  late final _company = TextEditingController(text: _c?.company ?? '');
  late final _email = TextEditingController(text: _c?.email ?? '');
  late final _phone = TextEditingController(text: _c?.phone ?? '');
  late final _notes = TextEditingController(text: _c?.notes ?? '');
  late final Set<int> _tags = {...?_c?.tags.map((t) => t.id)};
  List<FreelanceTag>? _allTags;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final t = await Repos.of(context).parity.freelance.tags();
        if (mounted) setState(() => _allTags = t);
      } on WriteFailure {
        if (mounted) setState(() => _allTags = const []);
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _company, _email, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_c == null ? 'عميل جديد' : 'تعديل العميل'),
        saveLabel: context.t(_c == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب'})) return;
          String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
          submit(
            () => Repos.of(context).parity.freelance.saveClient(_c?.id, {'name': _name.text.trim(), 'company': opt(_company), 'email': opt(_email), 'phone': opt(_phone), 'notes': opt(_notes), 'tagIds': _tags.toList()}),
            _c == null ? 'تمت إضافة العميل' : 'تم حفظ العميل',
          );
        },
        children: [
          MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 120, error: err('name'), onChanged: (_) => touch()),
          FormSection(child: MallyTextField(label: context.t('الشركة (اختياري)'), controller: _company, maxLength: 120, onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('رقم الموبايل (اختياري)'), controller: _phone, ltr: true, keyboardType: TextInputType.phone, maxLength: 30, error: err('phone'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('البريد الإلكتروني (اختياري)'), controller: _email, ltr: true, keyboardType: TextInputType.emailAddress, error: err('email'), onChanged: (_) => touch())),
          if ((_allTags ?? const []).isNotEmpty)
            FormSection(
              child: ChoiceGroup(label: context.t('الوسوم'), children: [
                for (final t in _allTags!) ChoicePill(label: t.name, selected: _tags.contains(t.id), onTap: () => setState(() => (_tags.contains(t.id) ? _tags.remove(t.id) : _tags.add(t.id), dirty = true))),
              ]),
            ),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 2000, onChanged: (_) => touch())),
        ],
      );
}

// ---------------------------------------------------------------- project

class ProjectScreen extends StatelessWidget {
  const ProjectScreen({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.freelance;
    return PlanningScaffold(
      title: context.t('المشروع'),
      body: ServerView<FreelanceProjectDetail>(
        load: () => repo.project(id),
        builder: (context, d, _) => _ProjectBody(d: d),
      ),
    );
  }
}

class _ProjectBody extends StatelessWidget {
  const _ProjectBody({required this.d});

  final FreelanceProjectDetail d;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pr = d.project;
    final f = pr.figures;
    final repo = Repos.of(context).parity.freelance;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
      GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(pr.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
            PopupMenuButton<String>(
              tooltip: context.t('إجراءات'),
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    await openForm(context, ProjectFormScreen(project: pr));
                  case 'archive':
                    await runAction(context, () => repo.archiveProject(pr.id, !pr.archived), pr.archived ? 'تمت الاستعادة' : 'تمت الأرشفة');
                  case 'client':
                    await pushPage(context, ClientScreen(id: pr.clientId));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                PopupMenuItem(value: 'client', child: Text(context.t('العميل'))),
                PopupMenuItem(value: 'archive', child: Text(context.t(pr.archived ? 'استعادة' : 'أرشفة'))),
              ],
            ),
          ]),
          Text([pr.clientName, if (pr.serviceType != null) pr.serviceType!].join(' · '), style: TextStyle(color: p.textMuted)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ToneBadge(label: context.t(freelanceProjectStatusLabels[pr.status] ?? pr.status), tone: _projectTone(pr.status)),
            ToneBadge(label: context.t('أولوية {0}', [context.t(freelancePriorityLabels[pr.priority] ?? pr.priority)]), tone: pr.priority == 'urgent' || pr.priority == 'high' ? Tone.warn : Tone.neutral),
            if (pr.deadline != null) ToneBadge(label: context.t('التسليم {0}', [context.longDate(pr.deadline!)]), tone: (pr.daysToDeadline ?? 99) < 0 ? Tone.bad : Tone.neutral),
            for (final t in pr.tags) ToneBadge(label: t.name, tone: Tone.neutral),
          ]),
          if (pr.description != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(pr.description!, style: TextStyle(fontSize: 12.5, height: 1.6, color: p.text))),
        ]),
      ),
      const SizedBox(height: 10),
      StatGrid(children: [
        StatTile(label: context.t('قيمة التعاقد'), child: SignedMoney(f.contractValue)),
        StatTile(label: context.t('المحصَّل'), hint: context.t('منه {0} لمحفظة', [moneyLabel(context, f.collectedToWallet)]), child: SignedMoney(f.collected)),
        StatTile(label: context.t('المتبقي للتحصيل'), child: SignedMoney(f.outstanding)),
        StatTile(label: context.t('متأخر'), child: SignedMoney(f.overdue, style: TextStyle(color: f.overdue.isPositive ? p.expense : null))),
        if (f.unscheduled != null) StatTile(label: context.t('غير مجدول'), child: SignedMoney(f.unscheduled!)),
      ]),
      PageHeading(
        context.t('المراحل'),
        action: TextButton.icon(onPressed: () => openForm(context, StageFormScreen(projectId: pr.id)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('مرحلة'))),
      ),
      if (d.stages.isEmpty)
        Text(context.t('لا توجد مراحل'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (var i = 0; i < d.stages.length; i++)
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () => openForm(context, StageFormScreen(projectId: pr.id, stage: d.stages[i])),
                  child: FigureRow(
                    label: d.stages[i].name,
                    hint: [
                      if (d.stages[i].dueDate != null) context.t('الاستحقاق {0}', [context.longDate(d.stages[i].dueDate!)]),
                      if (d.stages[i].completedAt != null) context.t('انتهت {0}', [context.longDate(d.stages[i].completedAt!)]),
                    ].join(' · '),
                    value: ToneBadge(
                      label: context.t(freelanceStageStatusLabels[d.stages[i].status] ?? d.stages[i].status),
                      tone: d.stages[i].status == 'done' ? Tone.good : d.stages[i].status == 'cancelled' ? Tone.neutral : d.stages[i].status == 'changes_requested' ? Tone.warn : Tone.brand,
                    ),
                  ),
                ),
              ),
              if (d.stages.length > 1)
                Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final (dir, icon, tip) in const [(-1, LucideIcons.chevronUp, 'تحريك لأعلى'), (1, LucideIcons.chevronDown, 'تحريك لأسفل')])
                    SizedBox(
                      width: 36,
                      height: 28,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: context.t(tip),
                        iconSize: 18,
                        icon: Icon(icon),
                        onPressed: i + dir < 0 || i + dir >= d.stages.length
                            ? null
                            : () {
                                final ids = [for (final st in d.stages) st.id];
                                final moved = ids.removeAt(i);
                                ids.insert(i + dir, moved);
                                runAction(context, () => Repos.of(context).parity.freelance.reorderStages(pr.id, ids), 'تم تغيير الترتيب');
                              },
                      ),
                    ),
                ]),
            ]),
        ]),
      PageHeading(
        context.t('الدفعات المستحقة'),
        action: TextButton.icon(onPressed: () => openForm(context, ObligationFormScreen(projectId: pr.id, stages: d.stages)), icon: const Icon(LucideIcons.plus, size: 15), label: Text(context.t('دفعة'))),
      ),
      if (d.obligations.isEmpty)
        Text(context.t('لا توجد دفعات مجدولة'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (final o in d.obligations)
            InkWell(
              onTap: () => _obligationActions(context, o),
              child: FigureRow(
                label: o.description,
                hint: [context.longDate(o.dueDate), context.t(freelanceObligationStatusLabels[o.status] ?? o.status), if (o.stageName != null) o.stageName!, if (o.cancelReason != null) o.cancelReason!].join(' · '),
                value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  SignedMoney(o.amount, style: TextStyle(decoration: o.status == 'cancelled' ? TextDecoration.lineThrough : null)),
                  if (o.open && o.collected.isPositive) Text(context.t('المتبقي {0}', [moneyLabel(context, o.remaining)]), style: TextStyle(fontSize: 11, color: p.textFaint)),
                  ToneBadge(label: context.t(freelanceObligationStatusLabels[o.status] ?? o.status), tone: _obligationTone(o.status)),
                ]),
              ),
            ),
        ]),
      PageHeading(
        context.t('التحصيلات'),
        action: TextButton.icon(onPressed: () => openForm(context, ReceiptFormScreen(projectId: pr.id, obligations: d.obligations.where((o) => o.open).toList())), icon: const Icon(LucideIcons.banknote, size: 15), label: Text(context.t('تحصيل'))),
      ),
      if (d.receipts.isEmpty)
        Text(context.t('لم يُسجل تحصيل بعد'), style: TextStyle(color: p.textMuted))
      else
        FigureCard(children: [
          for (final r in d.receipts)
            FigureRow(
              label: context.longDate(r.date),
              hint: [r.method == 'wallet' ? '${r.walletName ?? ''} · ${r.incomeSourceName ?? ''}' : context.t('بدون محفظة'), if (r.notes != null) r.notes!, if (r.reversed) context.t('ملغى: {0}', [r.reversalReason ?? ''])].join(' · '),
              value: Row(mainAxisSize: MainAxisSize.min, children: [
                SignedMoney(r.amount, style: TextStyle(decoration: r.reversed ? TextDecoration.lineThrough : null)),
                if (!r.reversed)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: context.t('إلغاء التحصيل'),
                    icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted),
                    onPressed: () async {
                      final reason = await askReason(context, title: context.t('إلغاء التحصيل'), message: context.t('يبقى التحصيل في السجل ملغى، ويُحذف دخله من المحفظة إن كان لها.'), confirmLabel: context.t('إلغاء التحصيل'));
                      if (reason != null && context.mounted) await runAction(context, () => repo.reverseReceipt(r.id, reason), 'تم إلغاء التحصيل');
                    },
                  ),
              ]),
            ),
        ]),
      if (d.events.isNotEmpty) ...[
        PageHeading(context.t('سجل المشروع')),
        FigureCard(children: [for (final e in d.events.take(15)) FigureRow(label: context.t(freelanceEventLabels[e.kind] ?? e.kind), value: Text(context.timestamp(e.at), style: TextStyle(fontSize: 11.5, color: p.textFaint)))]),
      ],
    ]);
  }

  Future<void> _obligationActions(BuildContext context, FreelanceObligation o) async {
    final repo = Repos.of(context).parity.freelance;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (o.open) ListTile(leading: const Icon(LucideIcons.banknote), title: Text(context.t('تسجيل تحصيل')), onTap: () => Navigator.pop(sheet, 'collect')),
          if (o.status != 'cancelled') ListTile(leading: const Icon(LucideIcons.pencil), title: Text(context.t('تعديل')), onTap: () => Navigator.pop(sheet, 'edit')),
          if (o.open) ListTile(leading: const Icon(LucideIcons.ban), title: Text(context.t('إلغاء الدفعة')), onTap: () => Navigator.pop(sheet, 'cancel')),
          if (o.status == 'cancelled') ListTile(leading: const Icon(LucideIcons.rotateCcw), title: Text(context.t('إعادة فتح')), onTap: () => Navigator.pop(sheet, 'reopen')),
        ]),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'collect':
        await openForm(context, ReceiptFormScreen(projectId: o.projectId, obligations: [o], obligationId: o.id));
      case 'edit':
        await openForm(context, ObligationFormScreen(projectId: o.projectId, stages: d.stages, obligation: o));
      case 'cancel':
        final reason = await askReason(context, title: context.t('إلغاء الدفعة'), message: context.t('تبقى في السجل ملغاة ولا تُحسب في المتبقي.'), confirmLabel: context.t('إلغاء الدفعة'));
        if (reason != null && context.mounted) await runAction(context, () => repo.cancelObligation(o.id, reason), 'تم الإلغاء');
      case 'reopen':
        await runAction(context, () => repo.reopenObligation(o.id), 'تمت إعادة الفتح');
    }
  }
}

class ProjectFormScreen extends StatefulWidget {
  const ProjectFormScreen({super.key, this.project, this.clientId});

  final FreelanceProject? project;
  final int? clientId;

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> with FormStateKit {
  late final FreelanceProject? _pr = widget.project;
  late int? _client = _pr?.clientId ?? widget.clientId;
  late final _name = TextEditingController(text: _pr?.name ?? '');
  late final _amount = TextEditingController(text: _pr == null ? '' : plainAmount(_pr.agreedAmount));
  late final _service = TextEditingController(text: _pr?.serviceType ?? '');
  late final _description = TextEditingController(text: _pr?.description ?? '');
  late final _notes = TextEditingController(text: _pr?.notes ?? '');
  late String _status = _pr?.status ?? 'active';
  late String _priority = _pr?.priority ?? 'medium';
  late DateTime? _start = _pr?.startDate;
  late DateTime? _deadline = _pr?.deadline;
  late final Set<int> _tags = {...?_pr?.tags.map((t) => t.id)};
  final _stages = TextEditingController();
  List<FreelanceClient>? _clients;
  List<FreelanceTag> _allTags = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repo = Repos.of(context).parity.freelance;
      try {
        final c = await repo.clients();
        final t = await repo.tags();
        if (mounted) setState(() => (_clients = c.where((x) => !x.archived || x.id == _client).toList(), _allTags = t));
      } on WriteFailure {
        if (mounted) setState(() => _clients = const []);
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _service, _description, _notes, _stages]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_pr == null ? 'مشروع جديد' : 'تعديل المشروع'),
        saveLabel: context.t(_pr == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (_client == null) 'clientId': 'اختر العميل',
            if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
            if (!amountOk(_amount.text, allowZero: true)) 'agreedAmount': 'أدخل مبلغاً صحيحاً',
          })) {
            return;
          }
          String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
          final stages = [for (final l in _stages.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
          submit(
            () => Repos.of(context).parity.freelance.saveProject(_pr?.id, {
              'clientId': _client,
              'name': _name.text.trim(),
              'description': opt(_description),
              'serviceType': opt(_service),
              'agreedAmount': _amount.text.trim(),
              'status': _status,
              'priority': _priority,
              'startDate': _start == null ? null : isoDay(_start!),
              'deadline': _deadline == null ? null : isoDay(_deadline!),
              'notes': opt(_notes),
              'tagIds': _tags.toList(),
              if (_pr == null && stages.isNotEmpty) 'stages': stages,
            }),
            _pr == null ? 'تمت إضافة المشروع' : 'تم حفظ المشروع',
          );
        },
        children: [
          _clients == null
              ? Text(context.t('جارٍ التحميل…'))
              : _clients!.isEmpty
                  ? Notice(text: context.t('أضف عميلاً أولاً.'), tone: Tone.warn)
                  : ChoiceGroup(label: context.t('العميل'), error: err('clientId'), children: [
                      for (final c in _clients!) ChoicePill(label: c.name, icon: LucideIcons.userRound, selected: _client == c.id, onTap: () => setState(() => (_client = c.id, dirty = true))),
                    ]),
          FormSection(child: MallyTextField(label: context.t('اسم المشروع'), controller: _name, maxLength: 150, error: err('name'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('المبلغ المتفق عليه'), controller: _amount, error: err('agreedAmount'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('نوع الخدمة (اختياري)'), controller: _service, maxLength: 80, onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('الحالة'), children: [
              for (final s in freelanceProjectStatusLabels.entries) ChoicePill(label: context.t(s.value), selected: _status == s.key, onTap: () => setState(() => (_status = s.key, dirty = true))),
            ]),
          ),
          FormSection(
            child: ChoiceGroup(label: context.t('الأولوية'), children: [
              for (final s in freelancePriorityLabels.entries) ChoicePill(label: context.t(s.value), selected: _priority == s.key, onTap: () => setState(() => (_priority = s.key, dirty = true))),
            ]),
          ),
          FormSection(child: OptionalDateChoice(label: context.t('تاريخ البدء'), value: _start, onChanged: (d) => setState(() => (_start = d, dirty = true)))),
          FormSection(child: OptionalDateChoice(label: context.t('الموعد النهائي'), value: _deadline, error: err('deadline'), onChanged: (d) => setState(() => (_deadline = d, dirty = true)))),
          if (_allTags.isNotEmpty)
            FormSection(
              child: ChoiceGroup(label: context.t('الوسوم'), children: [
                for (final t in _allTags) ChoicePill(label: t.name, selected: _tags.contains(t.id), onTap: () => setState(() => (_tags.contains(t.id) ? _tags.remove(t.id) : _tags.add(t.id), dirty = true))),
              ]),
            ),
          FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLines: 3, maxLength: 2000, onChanged: (_) => touch())),
          if (_pr == null) FormSection(child: MallyTextField(label: context.t('المراحل (سطر لكل مرحلة، اختياري)'), controller: _stages, maxLines: 4, onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 4000, onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t('المبلغ المتفق عليه ليس دخلاً: الدخل يُسجَّل عند التحصيل إلى محفظة.'))),
        ],
      );
}

class StageFormScreen extends StatefulWidget {
  const StageFormScreen({super.key, required this.projectId, this.stage});

  final int projectId;
  final FreelanceStage? stage;

  @override
  State<StageFormScreen> createState() => _StageFormScreenState();
}

class _StageFormScreenState extends State<StageFormScreen> with FormStateKit {
  late final FreelanceStage? _s = widget.stage;
  late final _name = TextEditingController(text: _s?.name ?? '');
  late final _description = TextEditingController(text: _s?.description ?? '');
  late String _status = _s?.status ?? 'todo';
  late DateTime? _start = _s?.startDate;
  late DateTime? _due = _s?.dueDate;
  late DateTime? _done = _s?.completedAt;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_s == null ? 'مرحلة جديدة' : 'تعديل المرحلة'),
        saveLabel: context.t(_s == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب'})) return;
          final repo = Repos.of(context).parity.freelance;
          final body = {
            'name': _name.text.trim(),
            'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
            'status': _status,
            'startDate': _start == null ? null : isoDay(_start!),
            'dueDate': _due == null ? null : isoDay(_due!),
            'completedAt': _status == 'done' ? isoDay(_done ?? today()) : null,
            'notes': _s?.notes,
          };
          submit(() => _s == null ? repo.addStage(widget.projectId, body) : repo.updateStage(_s.id, body), 'تم الحفظ');
        },
        children: [
          MallyTextField(label: context.t('اسم المرحلة'), controller: _name, maxLength: 120, error: err('name'), onChanged: (_) => touch()),
          FormSection(
            child: ChoiceGroup(label: context.t('الحالة'), children: [
              for (final s in freelanceStageStatusLabels.entries) ChoicePill(label: context.t(s.value), selected: _status == s.key, onTap: () => setState(() => (_status = s.key, dirty = true))),
            ]),
          ),
          FormSection(child: OptionalDateChoice(label: context.t('تاريخ البدء'), value: _start, onChanged: (d) => setState(() => (_start = d, dirty = true)))),
          FormSection(child: OptionalDateChoice(label: context.t('تاريخ الاستحقاق'), value: _due, error: err('dueDate'), onChanged: (d) => setState(() => (_due = d, dirty = true)))),
          if (_status == 'done') FormSection(child: OptionalDateChoice(label: context.t('تاريخ الانتهاء'), value: _done ?? today(), onChanged: (d) => setState(() => (_done = d, dirty = true)))),
          FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLines: 3, maxLength: 2000, onChanged: (_) => touch())),
        ],
      );
}

class ObligationFormScreen extends StatefulWidget {
  const ObligationFormScreen({super.key, required this.projectId, required this.stages, this.obligation});

  final int projectId;
  final List<FreelanceStage> stages;
  final FreelanceObligation? obligation;

  @override
  State<ObligationFormScreen> createState() => _ObligationFormScreenState();
}

class _ObligationFormScreenState extends State<ObligationFormScreen> with FormStateKit {
  late final FreelanceObligation? _o = widget.obligation;
  late final _description = TextEditingController(text: _o?.description ?? '');
  late final _amount = TextEditingController(text: _o == null ? '' : plainAmount(_o.amount));
  late final _notes = TextEditingController(text: _o?.notes ?? '');
  late DateTime _due = _o?.dueDate ?? today();
  late int? _stage = _o?.stageId;

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_o == null ? 'دفعة مستحقة جديدة' : 'تعديل الدفعة'),
        saveLabel: context.t(_o == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_description.text.trim().isEmpty) 'description': 'هذا الحقل مطلوب', if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً'})) return;
          final repo = Repos.of(context).parity.freelance;
          final body = {'stageId': _stage, 'description': _description.text.trim(), 'amount': _amount.text.trim(), 'dueDate': isoDay(_due), 'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim()};
          submit(() => _o == null ? repo.addObligation(widget.projectId, body) : repo.updateObligation(_o.id, body), 'تم الحفظ');
        },
        children: [
          MallyTextField(label: context.t('الوصف'), controller: _description, maxLength: 200, hint: context.t('مثال: الدفعة المقدمة'), error: err('description'), onChanged: (_) => touch()),
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ الاستحقاق'), value: _due, onChanged: (d) => setState(() => (_due = d, dirty = true)))),
          if (widget.stages.isNotEmpty)
            FormSection(
              child: ChoiceGroup(label: context.t('المرحلة (اختياري)'), children: [
                ChoicePill(label: context.t('بدون'), selected: _stage == null, onTap: () => setState(() => _stage = null)),
                for (final s in widget.stages) ChoicePill(label: s.name, selected: _stage == s.id, onTap: () => setState(() => (_stage = s.id, dirty = true))),
              ]),
            ),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 2000, onChanged: (_) => touch())),
        ],
      );
}

class ReceiptFormScreen extends StatefulWidget {
  const ReceiptFormScreen({super.key, required this.projectId, required this.obligations, this.obligationId});

  final int projectId;
  final List<FreelanceObligation> obligations;
  final int? obligationId;

  @override
  State<ReceiptFormScreen> createState() => _ReceiptFormScreenState();
}

class _ReceiptFormScreenState extends State<ReceiptFormScreen> with FormStateKit {
  late int? _obligation = widget.obligationId;
  late final _amount = TextEditingController(text: () {
    final o = widget.obligations.where((x) => x.id == widget.obligationId).firstOrNull;
    return o == null ? '' : plainAmount(o.remaining);
  }());
  final _notes = TextEditingController();
  DateTime _date = today();
  String _method = 'wallet';
  int? _wallet;
  int? _source;
  List<Wallet>? _wallets;
  List<RefOption>? _sources;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      try {
        final w = await movableWallets(context);
        final f = await repos.transactions.fetchFilterOptions();
        if (mounted) setState(() => (_wallets = w, _sources = f.incomeSources));
      } catch (_) {
        if (mounted) setState(() => (_wallets = const [], _sources = const []));
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل تحصيل'),
        saveLabel: context.t('تسجيل'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({
            if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً',
            if (_method == 'wallet' && _wallet == null) 'walletId': 'اختر المحفظة التي يُضاف إليها التحصيل',
            if (_method == 'wallet' && _source == null) 'incomeSourceId': 'اختر مصدر الدخل',
          })) {
            return;
          }
          submit(
            () => Repos.of(context).parity.freelance.recordReceipt(widget.projectId, {
              'obligationId': _obligation,
              'amount': _amount.text.trim(),
              'date': isoDay(_date),
              'method': _method,
              'walletId': _method == 'wallet' ? _wallet : null,
              'incomeSourceId': _method == 'wallet' ? _source : null,
              'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            }),
            'تم تسجيل التحصيل',
          );
        },
        children: [
          if (widget.obligations.isNotEmpty)
            ChoiceGroup(label: context.t('عن دفعة'), children: [
              ChoicePill(label: context.t('دفعة مقدمة بدون جدول'), selected: _obligation == null, onTap: () => setState(() => _obligation = null)),
              for (final o in widget.obligations) ChoicePill(label: '${o.description} · ${moneyLabel(context, o.remaining)}', selected: _obligation == o.id, onTap: () => setState(() => (_obligation = o.id, _amount.text = plainAmount(o.remaining), dirty = true))),
            ]),
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _date, onChanged: (d) => setState(() => _date = d))),
          FormSection(
            child: ChoiceGroup(label: context.t('طريقة التسجيل'), children: [
              for (final m in freelanceReceiptMethodLabels.entries) ChoicePill(label: context.t(m.value), selected: _method == m.key, onTap: () => setState(() => (_method = m.key, dirty = true))),
            ]),
          ),
          if (_method == 'wallet') ...[
            FormSection(child: WalletChoice(label: context.t('المحفظة'), wallets: _wallets, value: _wallet, error: err('walletId'), onChanged: (v) => setState(() => (_wallet = v, dirty = true)))),
            FormSection(
              child: _sources == null
                  ? Text(context.t('جارٍ التحميل…'))
                  : ChoiceGroup(label: context.t('مصدر الدخل'), error: err('incomeSourceId'), children: [
                      for (final s in _sources!) ChoicePill(label: s.name, selected: _source == s.id, onTap: () => setState(() => (_source = s.id, dirty = true))),
                    ]),
            ),
          ],
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 1000, onChanged: (_) => touch())),
          FormSection(child: Notice(text: context.t(_method == 'wallet' ? 'يُسجَّل دخلاً في المحفظة تحت مصدر الدخل المختار، ويزيد رصيدها.' : 'لا يغيّر أي رصيد ولا يُحسب دخلاً: يُتابع في المشروع فقط.'))),
        ],
      );
}

// ---------------------------------------------------------------- tags

class FreelanceTagsScreen extends StatelessWidget {
  const FreelanceTagsScreen({super.key});

  Future<void> _edit(BuildContext context, FreelanceTag? t) async {
    final c = TextEditingController(text: t?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(context.t(t == null ? 'وسم جديد' : 'تعديل الوسم')),
        content: TextField(controller: c, autofocus: true, maxLength: 40),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(context.t('إلغاء'))), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(context.t('حفظ')))],
      ),
    );
    c.dispose();
    if (name == null || name.isEmpty || !context.mounted) return;
    await runAction(context, () => Repos.of(context).parity.freelance.saveTag(t?.id, name: name, color: t?.color == null ? null : colorHex(t!.color!)), 'تم الحفظ');
  }

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.freelance;
    return PlanningScaffold(
      title: context.t('الوسوم'),
      actions: [IconButton(tooltip: context.t('وسم جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => _edit(context, null))],
      body: ServerView<List<FreelanceTag>>(
        load: repo.tags,
        builder: (context, tags, _) {
          final p = context.palette;
          if (tags.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.tags, title: context.t('لا توجد وسوم'), text: context.t('صنّف عملاءك ومشاريعك بوسوم مثل «تصميم» أو «شركات».'))]);
          return ListView(padding: const EdgeInsets.all(16), children: [
            GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final t in tags)
                  NavRow(
                    icon: LucideIcons.tag,
                    label: t.name,
                    hint: context.t('{0} عميل · {1} مشروع', [t.clientCount, t.projectCount]),
                    onTap: () => _edit(context, t),
                    trailing: IconButton(
                      tooltip: context.t('حذف'),
                      icon: Icon(LucideIcons.trash2, size: 16, color: p.expense),
                      onPressed: () async {
                        if (!await confirmAction(context, title: context.t('حذف الوسم'), message: t.name, confirmLabel: context.t('حذف'))) return;
                        if (context.mounted) await runAction(context, () => repo.deleteTag(t.id), 'تم الحذف');
                      },
                    ),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
