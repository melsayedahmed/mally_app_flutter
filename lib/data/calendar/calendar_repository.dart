import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart';
import '../wallets/wallets_repository.dart';

// ---------------------------------------------------------------- calendar (shared calendar.ts)

const calendarTypes = ['recurring', 'salary', 'installments', 'cards', 'associations', 'certificates', 'debts', 'loans', 'freelance', 'life_events', 'tasks'];
const calendarTypeLabels = {
  'recurring': 'المعاملات المتكررة',
  'salary': 'المرتب',
  'installments': 'أقساط القروض',
  'cards': 'بطاقات الائتمان',
  'associations': 'الجمعيات',
  'certificates': 'الشهادات وعوائدها',
  'debts': 'الديون',
  'loans': 'السلف',
  'freelance': 'الفريلانس',
  'life_events': 'المناسبات الكبرى',
  'tasks': 'المهام',
};
const calendarSourceLabels = {
  'recurring_income': 'دخل متكرر',
  'recurring_expense': 'مصروف متكرر',
  'recurring_transfer': 'تحويل متكرر',
  'salary': 'المرتب',
  'debt_installment': 'قسط قرض',
  'card_payment': 'سداد بطاقة',
  'association_payment': 'قسط جمعية',
  'association_collection': 'استلام جمعية',
  'certificate_return': 'عائد شهادة',
  'certificate_maturity': 'استحقاق شهادة',
  'debt_due': 'موعد سداد دين',
  'loan_due': 'موعد استرداد سلفة',
  'freelance_payment': 'دفعة فريلانس',
  'life_event_payment': 'دفعة مخططة لمناسبة',
  'life_event_target': 'موعد مناسبة',
  'task': 'مهمة',
};
const calendarStatusLabels = {'done': 'تم', 'skipped': 'تم تخطيه', 'overdue': 'متأخر', 'today': 'اليوم', 'soon': 'قريباً', 'scheduled': 'مجدول'};

/// One dated money event (or task) of the account, read from the record that schedules it.
class CalendarEvent {
  const CalendarEvent({
    required this.key,
    required this.type,
    required this.source,
    required this.flow,
    required this.date,
    required this.name,
    required this.number,
    required this.count,
    required this.amount,
    required this.total,
    required this.currency,
    required this.walletName,
    required this.status,
    required this.url,
  });

  factory CalendarEvent.fromJson(Json j) => CalendarEvent(
        key: j['key'] as String,
        type: j.str('type') ?? 'recurring',
        source: j.str('source') ?? 'task',
        flow: j.str('flow') ?? 'neutral',
        date: j.day('date'),
        name: j.str('name') ?? '',
        number: j['number'] as int?,
        count: j['count'] as int?,
        amount: j.moneyOrNull('amount'),
        total: j.moneyOrNull('total'),
        currency: j.str('currency') ?? 'EGP',
        walletName: j.str('walletName'),
        status: j.str('status') ?? 'scheduled',
        url: j.str('url') ?? '/calendar',
      );

  final String key;
  final String type;
  final String source;

  /// income (money expected in) · expense (out) · neutral (between your own money, or a task).
  final String flow;
  final DateTime date;
  final String name;
  final int? number;
  final int? count;

  /// What is expected (what is left of it when partly paid); null: no amount.
  final Money? amount;

  /// The full amount when only part is left.
  final Money? total;
  final String currency;
  final String? walletName;

  /// done · skipped · overdue · today · soon · scheduled
  final String status;

  /// Where the record opens (a web path; the app opens its own screen for it).
  final String url;

  bool get isDone => status == 'done' || status == 'skipped';
}

/// The range's totals in one currency (never converted).
class CalendarSummary {
  const CalendarSummary({required this.currency, required this.income, required this.expense, required this.incomeLeft, required this.expenseLeft, required this.overdue});

  final String currency;
  final Money income;
  final Money expense;
  final Money incomeLeft;
  final Money expenseLeft;
  final int overdue;
}

class CalendarRange {
  const CalendarRange({required this.today, required this.events, required this.summary, required this.overdueBefore});

  factory CalendarRange.fromJson(Json j) => CalendarRange(
        today: j.day('today'),
        events: [for (final e in j.list('events')) CalendarEvent.fromJson(e)],
        summary: [
          for (final s in j.list('summary'))
            CalendarSummary(
              currency: s['currency'] as String,
              income: s.money('income'),
              expense: s.money('expense'),
              incomeLeft: s.money('incomeLeft'),
              expenseLeft: s.money('expenseLeft'),
              overdue: s['overdue'] as int? ?? 0,
            ),
        ],
        overdueBefore: [for (final e in j.list('overdueBefore')) CalendarEvent.fromJson(e)],
      );

  final DateTime today;
  final List<CalendarEvent> events;
  final List<CalendarSummary> summary;

  /// Overdue before the range (same filters), oldest first: nothing late is hidden by the view.
  final List<CalendarEvent> overdueBefore;
}

/// The server accepts at most this many days in one request.
const calendarMaxDays = 100;

// ---------------------------------------------------------------- tasks (shared tasks.ts)

const taskCategories = ['call', 'meeting', 'follow_up', 'personal', 'payment', 'errand', 'other'];
const taskCategoryLabels = {'call': 'مكالمة', 'meeting': 'اجتماع', 'follow_up': 'متابعة مشروع', 'personal': 'مهمة شخصية', 'payment': 'دفعة أو التزام مالي', 'errand': 'مشوار', 'other': 'أخرى'};
const taskPriorityLabels = {'low': 'منخفضة', 'medium': 'متوسطة', 'high': 'عالية'};
const taskRecurrenceLabels = {'none': 'مرة واحدة', 'daily': 'يومياً', 'weekly': 'أسبوعياً', 'monthly': 'شهرياً'};
const taskLinkTypes = ['association', 'debt', 'card', 'certificate', 'asset'];
const taskLinkLabels = {'association': 'جمعية', 'debt': 'قرض أو دين', 'card': 'بطاقة ائتمان', 'certificate': 'شهادة', 'asset': 'أصل'};
const taskStateLabels = {'overdue': 'متأخرة', 'today': 'اليوم', 'soon': 'قريباً', 'scheduled': 'مجدولة', 'completed': 'مكتملة', 'cancelled': 'ملغاة'};

class TaskLink {
  const TaskLink({required this.type, required this.id, required this.name, required this.url});

  final String type;
  final int id;

  /// null: the record was deleted since.
  final String? name;
  final String url;
}

class CalendarTask {
  const CalendarTask({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.time,
    required this.deadline,
    required this.category,
    required this.priority,
    required this.status,
    required this.state,
    required this.recurrence,
    required this.recurrenceUntil,
    required this.link,
    required this.remind,
  });

  factory CalendarTask.fromJson(Json j) {
    final link = j['link'] as Json?;
    return CalendarTask(
      id: j['id'] as int,
      title: j['title'] as String,
      description: j.str('description'),
      date: j.day('date'),
      time: j.str('time'),
      deadline: j.dayOrNull('deadline'),
      category: j.str('category') ?? 'other',
      priority: j.str('priority') ?? 'medium',
      status: j.str('status') ?? 'not_started',
      state: j.str('state') ?? 'scheduled',
      recurrence: j.str('recurrence') ?? 'none',
      recurrenceUntil: j.dayOrNull('recurrenceUntil'),
      link: link == null ? null : TaskLink(type: link['type'] as String, id: link['id'] as int, name: link['name'] as String?, url: link.str('url') ?? ''),
      remind: j['remind'] as bool? ?? true,
    );
  }

  final int id;
  final String title;
  final String? description;
  final DateTime date;

  /// "HH:MM" (Cairo), or null.
  final String? time;
  final DateTime? deadline;
  final String category;
  final String priority;

  /// not_started · in_progress · completed · cancelled
  final String status;

  /// overdue · today · soon · scheduled · completed · cancelled (computed by the server).
  final String state;
  final String recurrence;
  final DateTime? recurrenceUntil;
  final TaskLink? link;
  final bool remind;

  bool get isOpen => status == 'not_started' || status == 'in_progress';
}

class TaskList {
  const TaskList({required this.tasks, required this.upcoming, required this.overdue, required this.completed});

  final List<CalendarTask> tasks;
  final int upcoming;
  final int overdue;
  final int completed;
}

/// What the task form sends (taskCreateSchema / taskUpdateSchema).
class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.description,
    required this.date,
    required this.time,
    required this.deadline,
    required this.category,
    required this.priority,
    required this.recurrence,
    required this.recurrenceUntil,
    required this.linkType,
    required this.linkId,
    required this.remind,
  });

  final String title;
  final String description;
  final DateTime date;
  final String? time;
  final DateTime? deadline;
  final String category;
  final String priority;
  final String recurrence;
  final DateTime? recurrenceUntil;
  final String? linkType;
  final int? linkId;
  final bool remind;

  Json toJson() => {
        'title': title.trim(),
        'description': description.trim(),
        'date': isoDay(date),
        'time': time,
        'deadline': deadline == null ? null : isoDay(deadline!),
        'category': category,
        'priority': priority,
        'recurrence': recurrence,
        'recurrenceUntil': recurrence == 'none' || recurrenceUntil == null ? null : isoDay(recurrenceUntil!),
        'link': linkType != null && linkId != null ? {'type': linkType, 'id': linkId} : null,
        'remind': remind,
      };
}

// ---------------------------------------------------------------- repository

abstract interface class CalendarRepository {
  /// [types] empty = all; [status] all · upcoming · overdue · done.
  Future<CalendarRange> range(DateTime from, DateTime to, {List<String> types = const [], int? walletId, String status = 'all'});

  /// [view] upcoming · overdue · completed · all.
  Future<TaskList> tasks(String view);

  Future<CalendarTask> task(int id);

  /// The account's records of one kind a task may point to.
  Future<List<(int, String)>> linkOptions(String type);

  Future<CalendarTask> createTask(TaskDraft draft);

  Future<CalendarTask> updateTask(int id, TaskDraft draft);

  /// Only to and from «in progress»: the other changes are actions.
  Future<CalendarTask> setInProgress(int id, bool inProgress);

  /// complete · cancel · reopen
  Future<void> taskAction(int id, String action);

  Future<void> deleteTask(int id);
}

class ApiCalendarRepository implements CalendarRepository {
  ApiCalendarRepository(this._api);

  final ApiClient _api;

  @override
  Future<CalendarRange> range(DateTime from, DateTime to, {List<String> types = const [], int? walletId, String status = 'all'}) => guardWrite(
        () async => CalendarRange.fromJson(await _api.get('/calendar', query: {'from': isoDay(from), 'to': isoDay(to), 'status': status, 'types': types.join(','), 'walletId': walletId}) as Json),
      );

  @override
  Future<TaskList> tasks(String view) => guardWrite(() async {
        final j = await _api.get('/tasks', query: {'view': view}) as Json;
        final c = j.obj('counts');
        return TaskList(tasks: [for (final t in j.list('tasks')) CalendarTask.fromJson(t)], upcoming: c['upcoming'] as int? ?? 0, overdue: c['overdue'] as int? ?? 0, completed: c['completed'] as int? ?? 0);
      });

  @override
  Future<CalendarTask> task(int id) => guardWrite(() async => CalendarTask.fromJson(await _api.get('/tasks/$id') as Json));

  @override
  Future<List<(int, String)>> linkOptions(String type) =>
      guardWrite(() async => [for (final o in (await _api.get('/tasks/link-options', query: {'type': type}) as List).cast<Json>()) (o['id'] as int, o['name'] as String)]);

  @override
  Future<CalendarTask> createTask(TaskDraft draft) => guardWrite(() async => CalendarTask.fromJson(await _api.post('/tasks', {...draft.toJson(), 'status': 'not_started'}) as Json));

  @override
  Future<CalendarTask> updateTask(int id, TaskDraft draft) => guardWrite(() async => CalendarTask.fromJson(await _api.patch('/tasks/$id', draft.toJson()) as Json));

  @override
  Future<CalendarTask> setInProgress(int id, bool inProgress) => guardWrite(() async => CalendarTask.fromJson(await _api.patch('/tasks/$id', {'status': inProgress ? 'in_progress' : 'not_started'}) as Json));

  @override
  Future<void> taskAction(int id, String action) => guardWrite(() => _api.post('/tasks/$id/$action'));

  @override
  Future<void> deleteTask(int id) => guardWrite(() => _api.delete('/tasks/$id'));
}

class UnavailableCalendarRepository implements CalendarRepository {
  const UnavailableCalendarRepository();

  @override
  Future<CalendarRange> range(DateTime from, DateTime to, {List<String> types = const [], int? walletId, String status = 'all'}) async => throw serverOnly;
  @override
  Future<TaskList> tasks(String view) async => throw serverOnly;
  @override
  Future<CalendarTask> task(int id) async => throw serverOnly;
  @override
  Future<List<(int, String)>> linkOptions(String type) async => throw serverOnly;
  @override
  Future<CalendarTask> createTask(TaskDraft draft) async => throw serverOnly;
  @override
  Future<CalendarTask> updateTask(int id, TaskDraft draft) async => throw serverOnly;
  @override
  Future<CalendarTask> setInProgress(int id, bool inProgress) async => throw serverOnly;
  @override
  Future<void> taskAction(int id, String action) async => throw serverOnly;
  @override
  Future<void> deleteTask(int id) async => throw serverOnly;
}
