import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/calendar/calendar_repository.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import '../planning/common.dart';
import 'task_form.dart';

/// Weeks start on Saturday, as in Egypt (0 = Sunday … 6 = Saturday).
const _weekStart = 6;
const _agendaDays = 30;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _add(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);
DateTime startOfWeek(DateTime d) => _add(d, -((d.weekday % 7 - _weekStart + 7) % 7));

/// The days a view asks the server for: a month grid (whole weeks), a week, or the next 30 days.
(DateTime, DateTime) calendarRange(String view, DateTime anchor) {
  if (view == 'week') {
    final from = startOfWeek(anchor);
    return (from, _add(from, 6));
  }
  if (view == 'agenda') return (_day(anchor), _add(anchor, _agendaDays - 1));
  final first = DateTime(anchor.year, anchor.month, 1);
  final last = DateTime(anchor.year, anchor.month + 1, 0);
  return (startOfWeek(first), _add(startOfWeek(last), 6));
}

IconData calendarTypeIcon(String type) => switch (type) {
      'recurring' => LucideIcons.repeat,
      'salary' => LucideIcons.wallet,
      'installments' || 'debts' => LucideIcons.landmark,
      'cards' => LucideIcons.creditCard,
      'associations' => LucideIcons.users,
      'certificates' => LucideIcons.scrollText,
      'loans' => LucideIcons.handCoins,
      'freelance' => LucideIcons.briefcase,
      'life_events' => LucideIcons.flaskConical,
      _ => LucideIcons.listChecks,
    };

/// Income green, expenses amber, own-money moves blue; overdue red; done quiet.
(Color, Color) eventColors(MallyPalette p, CalendarEvent e) {
  if (e.status == 'overdue') return (p.expenseSoft, p.expense);
  if (e.isDone) return (p.neutralSoft, p.textFaint);
  return switch (e.flow) { 'income' => (p.incomeSoft, p.income), 'expense' => (p.warningSoft, p.warning), _ => (neutralFlowSoft(p), neutralFlow(p)) };
}

Tone calendarStatusTone(String s) => switch (s) { 'done' => Tone.good, 'overdue' => Tone.bad, 'today' => Tone.warn, 'soon' => Tone.brand, _ => Tone.neutral };

/// «التقويم المالي» (web CalendarPage + TasksPanel): every dated money event of
/// the account — recurring transactions, salary, loan installments, card
/// payments, associations, certificate returns, debts, loans, freelance,
/// life events — read from the records themselves, plus the account's tasks.
/// Each event opens its record; totals are per currency, never converted.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.openTask, this.tasksFirst = false});

  /// A task to open at once (`?task=ID` from a notification or an event).
  final int? openTask;
  final bool tasksFirst;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late String _tab = widget.tasksFirst ? 'tasks' : 'calendar';

  @override
  void initState() {
    super.initState();
    if (widget.openTask != null) WidgetsBinding.instance.addPostFrameCallback((_) => openTaskById(context, widget.openTask!));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PlanningScaffold(
      title: context.t('التقويم المالي'),
      actions: [
        IconButton(
          tooltip: context.t('مهمة جديدة'),
          onPressed: () => openTaskForm(context),
          icon: Icon(LucideIcons.listPlus, color: p.brandText),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Segmented<String>(options: [('calendar', context.t('التقويم')), ('tasks', context.t('المهام'))], value: _tab, onChanged: (v) => setState(() => _tab = v)),
        ),
      ),
      body: _tab == 'calendar' ? const _CalendarTab() : const TasksTab(),
    );
  }
}

/// Opens a task by id (a notification, a calendar event): open ones in the form; the rest say so.
Future<void> openTaskById(BuildContext context, int id) async {
  try {
    final task = await Repos.of(context).calendar.task(id);
    if (!context.mounted) return;
    if (task.isOpen) {
      await openTaskForm(context, task: task);
    } else {
      showDone(context, context.t('المهمة «{0}» {1}', [task.title, context.t(taskStateLabels[task.state] ?? task.state)]));
    }
  } on WriteFailure catch (e) {
    if (context.mounted) showProblem(context, context.t(e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message));
  }
}

class _CalendarTab extends StatefulWidget {
  const _CalendarTab();

  @override
  State<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<_CalendarTab> {
  String _view = 'month';
  DateTime _anchor = _day(DateTime.now());
  DateTime _selected = _day(DateTime.now());
  final Set<String> _types = {};
  int? _walletId;
  String _status = 'all';
  List<WalletOption>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final o = await Repos.of(context).transactions.fetchFilterOptions();
        if (mounted) setState(() => _wallets = o.wallets);
      } on Object {
        // The wallet filter is optional: the calendar works without it.
      }
    });
  }

  void _go(int dir) {
    HapticFeedback.selectionClick();
    setState(() {
      _anchor = _view == 'month' ? DateTime(_anchor.year, _anchor.month + dir, 1) : _add(_anchor, (_view == 'week' ? 7 : _agendaDays) * dir);
      _selected = _anchor;
    });
  }

  bool get _filtered => _types.isNotEmpty || _walletId != null || _status != 'all';

  Future<void> _pickWallet() async {
    final wallets = _wallets ?? const <WalletOption>[];
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(sheet.t('كل المحافظ')), trailing: _walletId == null ? const Icon(LucideIcons.check) : null, onTap: () => Navigator.of(sheet).pop(0)),
          for (final w in wallets) ListTile(title: Text(w.name), trailing: _walletId == w.id ? const Icon(LucideIcons.check) : null, onTap: () => Navigator.of(sheet).pop(w.id)),
        ]),
      ),
    );
    if (picked != null) setState(() => _walletId = picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final (from, to) = calendarRange(_view, _anchor);
    return ServerView<CalendarRange>(
      reloadKey: '$_view|$from|$to|${_types.join(',')}|$_walletId|$_status',
      load: () => repos.calendar.range(from, to, types: [for (final t in calendarTypes) if (_types.contains(t)) t], walletId: _walletId, status: _status),
      builder: (context, data, _) => _body(context, data, from, to),
    );
  }

  Widget _body(BuildContext context, CalendarRange data, DateTime from, DateTime to) {
    final p = context.palette;
    final byDay = <DateTime, List<CalendarEvent>>{};
    for (final e in data.events) {
      (byDay[e.date] ??= []).add(e);
    }
    final title = _view == 'month' ? context.monthLabel(_anchor.year, _anchor.month) : '${context.shortDate(from)} – ${context.shortDate(to)}';
    final nothing = data.events.isEmpty && data.overdueBefore.isEmpty;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        for (final s in data.summary) ...[
          GlassSurface(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: _SummaryFigure(label: context.t('الدخل المتوقع'), value: MoneyText(s.income, currency: s.currency, style: TextStyle(color: p.income)), left: context.t('لم يصل بعد'), leftValue: MoneyText(s.incomeLeft, currency: s.currency))),
                const SizedBox(width: 12),
                Expanded(child: _SummaryFigure(label: context.t('المصروفات والالتزامات المتوقعة'), value: MoneyText(s.expense, currency: s.currency), left: context.t('لم يُدفع بعد'), leftValue: MoneyText(s.expenseLeft, currency: s.currency))),
              ]),
              if (s.overdue > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('{0} موعد متأخر في هذه الفترة', [s.overdue]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.expense))),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        if (data.overdueBefore.isNotEmpty) ...[
          GlassSurface(
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: Icon(LucideIcons.triangleAlert, color: p.expense, size: 20),
                title: Text(context.t('{0} موعد متأخر قبل هذه الفترة', [data.overdueBefore.length]), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.expense)),
                children: [for (final e in data.overdueBefore) _EventRow(event: e, showDate: true)],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(children: [
            IconButton(tooltip: context.t('السابق'), onPressed: () => _go(-1), icon: Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronRight : LucideIcons.chevronLeft)),
            Expanded(child: Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
            IconButton(tooltip: context.t('التالي'), onPressed: () => _go(1), icon: Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight)),
            TextButton(
              onPressed: () => setState(() {
                _anchor = _day(DateTime.now());
                _selected = _anchor;
              }),
              child: Text(context.t('اليوم')),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Segmented<String>(options: [('month', context.t('شهر')), ('week', context.t('أسبوع')), ('agenda', context.t('قائمة'))], value: _view, onChanged: (v) => setState(() => _view = v)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final type in calendarTypes)
              if (type != 'life_events')
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoicePill(
                    label: context.t(calendarTypeLabels[type]!),
                    icon: calendarTypeIcon(type),
                    selected: _types.contains(type),
                    onTap: () => setState(() => _types.contains(type) ? _types.remove(type) : _types.add(type)),
                  ),
                ),
          ]),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (v, l) in const [('all', 'الكل'), ('upcoming', 'القادمة'), ('overdue', 'المتأخرة'), ('done', 'المنتهية')])
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoicePill(label: context.t(l), selected: _status == v, onTap: () => setState(() => _status = v))),
            if (_wallets != null && _wallets!.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoicePill(
                  label: _walletId == null ? context.t('كل المحافظ') : (_wallets!.where((w) => w.id == _walletId).firstOrNull?.name ?? ''),
                  icon: LucideIcons.wallet,
                  selected: _walletId != null,
                  onTap: _pickWallet,
                ),
              ),
            if (_filtered)
              TextButton(
                onPressed: () => setState(() {
                  _types.clear();
                  _walletId = null;
                  _status = 'all';
                }),
                child: Text(context.t('مسح الفلاتر')),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        if (nothing && !_filtered)
          GlassSurface(
            child: StateMessage(
              icon: LucideIcons.calendarRange,
              tone: StateTone.brand,
              title: context.t('لا مواعيد مالية في هذه الفترة'),
              description: context.t('تظهر هنا تلقائياً أقساط الجمعيات والقروض، وعوائد الشهادات، والمعاملات المتكررة، ومواعيد سداد البطاقات والديون، والمرتب، ومواعيد المناسبات الكبرى — من سجلاتك نفسها.'),
              actionLabel: context.t('أضف معاملة متكررة'),
              onAction: () => openLink(context, '/recurring-transactions'),
            ),
          )
        else if (data.events.isEmpty)
          GlassSurface(child: StateMessage(icon: LucideIcons.calendarClock, title: context.t('لا مواعيد مطابقة'), description: context.t('غيّر نوع الموعد أو المحفظة أو الحالة، أو انتقل إلى فترة أخرى.')))
        else if (_view == 'month') ...[
          _MonthGrid(from: from, to: to, month: _anchor.month, byDay: byDay, selected: _selected, today: data.today, onSelect: (d) => setState(() => _selected = d)),
          const SizedBox(height: 8),
          const _Legend(),
          const SizedBox(height: 4),
          _DayList(date: _selected, today: data.today, events: byDay[_selected] ?? const [], empty: context.t('لا مواعيد في هذا اليوم.')),
        ] else if (_view == 'week')
          for (var i = 0; i < 7; i++) _DayList(date: _add(from, i), today: data.today, events: byDay[_add(from, i)] ?? const [], empty: context.t('لا مواعيد.'))
        else
          for (final d in (byDay.keys.toList()..sort())) _DayList(date: d, today: data.today, events: byDay[d]!),
      ],
    );
  }
}

class _SummaryFigure extends StatelessWidget {
  const _SummaryFigure({required this.label, required this.value, required this.left, required this.leftValue});

  final String label;
  final Widget value;
  final String left;
  final Widget leftValue;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 2, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.textMuted)),
      DefaultTextStyle.merge(style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textStrong), child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: value)),
      Row(children: [
        Text('$left: ', style: TextStyle(fontSize: 11, color: p.textMuted)),
        Flexible(child: DefaultTextStyle.merge(style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.text), child: FittedBox(fit: BoxFit.scaleDown, child: leftValue))),
      ]),
    ]);
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.from, required this.to, required this.month, required this.byDay, required this.selected, required this.today, required this.onSelect});

  final DateTime from;
  final DateTime to;
  final int month;
  final Map<DateTime, List<CalendarEvent>> byDay;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final days = <DateTime>[for (var d = from; !d.isAfter(to); d = _add(d, 1)) d];
    final names = context.isEnglish ? const ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'] : const ['سبت', 'أحد', 'إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'];
    return GlassSurface(
      padding: const EdgeInsets.all(6),
      child: Column(children: [
        Row(children: [for (final n in names) Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(n, textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.textMuted))))]),
        for (var w = 0; w < days.length ~/ 7; w++)
          Row(children: [
            for (final d in days.sublist(w * 7, w * 7 + 7))
              Expanded(
                child: Builder(builder: (context) {
                  final list = byDay[d] ?? const <CalendarEvent>[];
                  final outside = d.month != month;
                  final isToday = d == today;
                  final isSelected = d == selected;
                  final overdue = list.any((e) => e.status == 'overdue');
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: '${context.longDate(d)}${list.isEmpty ? '' : ' — ${context.t('{0} مواعيد', [list.length])}'}',
                    child: Pressable(
                      onTap: () => onSelect(d),
                      haptic: PressHaptic.selection,
                      child: ExcludeSemantics(
                        child: Container(
                          height: 54,
                          margin: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(
                            color: isSelected ? p.brandSoft : null,
                            borderRadius: BorderRadius.circular(12),
                            border: isSelected ? Border.all(color: p.brandText, width: 1.4) : null,
                          ),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: isToday ? MallyColors.brand600 : null, shape: BoxShape.circle, border: overdue && !isToday ? Border.all(color: p.expense, width: 1.6) : null),
                              child: Text('${d.day}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: isToday ? Colors.white : (outside ? p.textFaint : p.text))),
                            ),
                            const SizedBox(height: 3),
                            SizedBox(
                              height: 6,
                              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                for (final e in list.take(4)) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: eventColors(p, e).$2, shape: BoxShape.circle)),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  );
                }),
              ),
          ]),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = [(p.income, 'دخل متوقع'), (p.warning, 'مصروف أو التزام'), (neutralFlow(p), 'نقل بين أموالك'), (p.expense, 'متأخر'), (p.textFaint, 'تم')];
    return Wrap(spacing: 12, runSpacing: 4, children: [
      for (final (c, l) in items)
        Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)), const SizedBox(width: 5), Text(context.t(l), style: TextStyle(fontSize: 11, color: p.textMuted))]),
    ]);
  }
}

class _DayList extends StatelessWidget {
  const _DayList({required this.date, required this.today, required this.events, this.empty});

  final DateTime date;
  final DateTime today;
  final List<CalendarEvent> events;
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isToday = date == today;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Semantics(
          header: true,
          child: Text('${context.weekday(date)} · ${context.longDate(date)}${isToday ? ' · ${context.t('اليوم')}' : ''}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: isToday ? p.brandText : p.textMuted)),
        ),
      ),
      if (events.isNotEmpty)
        GlassSurface(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [for (final e in events) _EventRow(event: e)]))
      else if (empty != null)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(empty!, style: TextStyle(fontSize: 12, color: p.textFaint))),
    ]);
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, this.showDate = false});

  final CalendarEvent event;
  final bool showDate;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.parse(event.url);
    final taskId = event.source == 'task' ? int.tryParse(uri.queryParameters['task'] ?? '') : null;
    if (taskId != null) return openTaskById(context, taskId);
    // The money events open their own records; the salary is the screen we come from.
    await openLink(context, event.url);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = event;
    final (bg, fg) = eventColors(p, e);
    final source = context.t(calendarSourceLabels[e.source] ?? e.source);
    return Pressable(
      onTap: () => _open(context),
      scale: 0.985,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(children: [
          IconTile(icon: calendarTypeIcon(e.type), background: bg, foreground: fg, size: 36, iconSize: 17, radius: 11),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name.isEmpty ? source : '$source — ${e.name}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: e.isDone ? p.textMuted : p.textStrong)),
              Text(
                [if (showDate) context.longDate(e.date), if (e.number != null && e.count != null) context.t('{0} من {1}', [e.number!, e.count!]), ?e.walletName].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: p.textMuted),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (e.amount != null) MoneyText(e.amount!, currency: e.currency, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: e.flow == 'income' ? p.income : (e.flow == 'expense' ? p.textStrong : neutralFlow(p)))),
            if (e.total != null) Text('${context.t('من أصل')} ${e.total!.formatAbs()}', style: TextStyle(fontSize: 10.5, color: p.textFaint)),
            const SizedBox(height: 3),
            ToneBadge(label: context.t(calendarStatusLabels[e.status] ?? e.status), tone: calendarStatusTone(e.status)),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- tasks

Tone taskTone(String state) => switch (state) { 'overdue' => Tone.bad, 'today' => Tone.warn, 'soon' => Tone.brand, 'completed' => Tone.good, _ => Tone.neutral };

/// The account's tasks: upcoming, overdue and completed, each with its actions.
class TasksTab extends StatefulWidget {
  const TasksTab({super.key});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  String _view = 'upcoming';

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return ServerView<TaskList>(
      reloadKey: _view,
      load: () => repos.calendar.tasks(_view),
      builder: (context, data, _) {
        final p = context.palette;
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (v, l, n) in [('upcoming', 'القادمة', data.upcoming), ('overdue', 'المتأخرة', data.overdue), ('completed', 'المكتملة', data.completed)])
                ChoicePill(label: n > 0 ? '${context.t(l)} ($n)' : context.t(l), selected: _view == v, onTap: () => setState(() => _view = v)),
            ]),
            const SizedBox(height: 12),
            if (data.tasks.isEmpty)
              GlassSurface(
                child: StateMessage(
                  icon: LucideIcons.listChecks,
                  tone: StateTone.brand,
                  title: context.t(_view == 'overdue' ? 'لا توجد مهام متأخرة' : (_view == 'completed' ? 'لا توجد مهام مكتملة بعد' : 'لا توجد مهام قادمة')),
                  description: _view == 'upcoming' ? context.t('أضف مكالمة أو اجتماعاً أو متابعة مشروع أو أي مهمة شخصية لتظهر في التقويم وتصلك تذكيراتها.') : null,
                  actionLabel: _view == 'upcoming' ? context.t('مهمة جديدة') : null,
                  onAction: _view == 'upcoming' ? () => openTaskForm(context) : null,
                ),
              )
            else
              for (final t in data.tasks) Padding(padding: const EdgeInsets.only(bottom: 10), child: TaskRow(task: t)),
            if (data.tasks.isNotEmpty) Text(context.t('إكمال الموعد أو إلغاؤه يضيف الموعد التالي تلقائياً'), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
          ],
        );
      },
    );
  }
}

class TaskRow extends StatelessWidget {
  const TaskRow({super.key, required this.task});

  final CalendarTask task;

  Future<void> _run(BuildContext context, Future<void> Function() call, String done) async {
    final repos = Repos.of(context);
    try {
      await call();
      repos.changed();
      if (context.mounted) showDone(context, context.t(done));
    } on WriteFailure catch (e) {
      if (context.mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = task;
    final repos = Repos.of(context);
    final dot = switch (t.priority) { 'high' => p.expense, 'medium' => p.warning, _ => p.textFaint };
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(label: context.t('الأولوية: {0}', [context.t(taskPriorityLabels[t.priority] ?? t.priority)]), child: Container(width: 10, height: 10, decoration: BoxDecoration(color: dot, shape: BoxShape.circle))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: t.isOpen ? p.textStrong : p.textMuted, decoration: t.isOpen ? null : TextDecoration.lineThrough)),
              const SizedBox(height: 2),
              Text(
                [
                  '${context.longDate(t.date)}${t.time == null ? '' : ' · ${t.time}'}',
                  if (t.deadline != null) context.t('آخر موعد {0}', [context.longDate(t.deadline!)]),
                  context.t(taskCategoryLabels[t.category] ?? t.category),
                  if (t.recurrence != 'none') context.t(taskRecurrenceLabels[t.recurrence]!),
                  if (t.status == 'in_progress') context.t('قيد التنفيذ'),
                ].join(' · '),
                style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
              ),
              if (t.link != null)
                InkWell(
                  onTap: () => openLink(context, t.link!.url),
                  child: Text('${context.t(taskLinkLabels[t.link!.type] ?? t.link!.type)}: ${t.link!.name ?? context.t('(محذوف)')}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.brandText)),
                ),
              if (t.description != null && t.description!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted))),
            ]),
          ),
          Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ToneBadge(label: context.t(taskStateLabels[t.state] ?? t.state), tone: taskTone(t.state))),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (t.isOpen) ...[
            IconButton(tooltip: context.t('إكمال المهمة'), onPressed: () => _run(context, () => repos.calendar.taskAction(t.id, 'complete'), 'تم إكمال المهمة'), icon: Icon(LucideIcons.circleCheck, color: p.income, size: 20)),
            if (t.status == 'not_started') IconButton(tooltip: context.t('بدء التنفيذ'), onPressed: () => _run(context, () => repos.calendar.setInProgress(t.id, true), 'المهمة قيد التنفيذ'), icon: Icon(LucideIcons.play, color: p.text, size: 19)),
            IconButton(tooltip: context.t('إلغاء المهمة'), onPressed: () => _run(context, () => repos.calendar.taskAction(t.id, 'cancel'), 'تم إلغاء المهمة'), icon: Icon(LucideIcons.circleX, color: p.textMuted, size: 19)),
            IconButton(tooltip: context.t('تعديل المهمة'), onPressed: () => openTaskForm(context, task: t), icon: Icon(LucideIcons.pencil, color: p.text, size: 18)),
          ] else
            IconButton(tooltip: context.t('إعادة فتح المهمة'), onPressed: () => _run(context, () => repos.calendar.taskAction(t.id, 'reopen'), 'أُعيد فتح المهمة'), icon: Icon(LucideIcons.rotateCcw, color: p.text, size: 19)),
          IconButton(
            tooltip: context.t('حذف المهمة'),
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: context.t('حذف المهمة'),
                message: t.recurrence != 'none' ? context.t('حذف «{0}»؟ المهمة متكررة: يتوقف تكرارها بحذف هذا الموعد، والمواعيد المكتملة تبقى في السجل.', [t.title]) : context.t('حذف «{0}»؟ لا يمكن التراجع.', [t.title]),
                confirmLabel: context.t('حذف'),
              );
              if (ok && context.mounted) await _run(context, () => repos.calendar.deleteTask(t.id), 'تم حذف المهمة');
            },
            icon: Icon(LucideIcons.trash2, color: p.expense, size: 18),
          ),
        ]),
      ]),
    );
  }
}
