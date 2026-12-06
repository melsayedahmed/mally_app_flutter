import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../server_repo.dart';

// Freelance work (web FreelancePage): clients, projects with stages, what the
// client owes on which date (obligations) and what was collected (receipts).
// The contract value is never income; a receipt is income only when it goes
// to a wallet. Every figure is the server's (packages/shared/freelance).

const freelanceProjectStatusLabels = {'lead': 'فرصة', 'quoted': 'عرض سعر', 'active': 'نشط', 'on_hold': 'متوقف مؤقتاً', 'completed': 'مكتمل', 'cancelled': 'ملغي'};
const freelancePriorityLabels = {'low': 'منخفضة', 'medium': 'متوسطة', 'high': 'عالية', 'urgent': 'عاجلة'};
const freelanceStageStatusLabels = {'todo': 'لم تبدأ', 'in_progress': 'قيد التنفيذ', 'review': 'مراجعة', 'changes_requested': 'تعديلات مطلوبة', 'done': 'منتهية', 'cancelled': 'ملغاة'};
const freelanceObligationStatusLabels = {'scheduled': 'مجدولة', 'due': 'مستحقة قريباً', 'partially_paid': 'مدفوعة جزئياً', 'paid': 'مدفوعة', 'overdue': 'متأخرة', 'cancelled': 'ملغاة'};
const freelanceReceiptMethodLabels = {'wallet': 'تسجيل التحصيل وإضافته إلى محفظة', 'no_wallet': 'تسجيل التحصيل بدون التأثير على المحفظة'};
const freelanceEventLabels = {
  'created': 'إنشاء المشروع',
  'edited': 'تعديل المشروع',
  'status_changed': 'تغيير الحالة',
  'archived': 'أرشفة',
  'restored': 'استعادة',
  'stage_added': 'إضافة مرحلة',
  'stage_edited': 'تعديل مرحلة',
  'stage_status': 'تغيير حالة مرحلة',
  'stages_reordered': 'إعادة ترتيب المراحل',
  'obligation_added': 'إضافة دفعة مستحقة',
  'obligation_edited': 'تعديل دفعة مستحقة',
  'obligation_cancelled': 'إلغاء دفعة مستحقة',
  'obligation_reopened': 'إعادة فتح دفعة مستحقة',
  'receipt_recorded': 'تسجيل تحصيل',
  'receipt_reversed': 'إلغاء تحصيل',
};

class FreelanceTag {
  const FreelanceTag({required this.id, required this.name, required this.color, this.clientCount = 0, this.projectCount = 0});
  factory FreelanceTag.fromJson(Json j) => FreelanceTag(id: j.intOr('id'), name: j.text('name'), color: j.colorOrNull('color'), clientCount: j.intOr('clientCount'), projectCount: j.intOr('projectCount'));
  final int id;
  final String name;
  final int? color;
  final int clientCount;
  final int projectCount;
}

class FreelanceFigures {
  const FreelanceFigures({required this.contractValue, required this.collected, required this.collectedToWallet, required this.collectedOffWallet, required this.outstanding, required this.overdue, this.scheduled, this.unscheduled});
  factory FreelanceFigures.fromJson(Json j) => FreelanceFigures(
        contractValue: j.money('contractValue'),
        collected: j.money('collected'),
        collectedToWallet: j.money('collectedToWallet'),
        collectedOffWallet: j.money('collectedOffWallet'),
        outstanding: j.money('outstanding'),
        overdue: j.money('overdue'),
        scheduled: j.moneyOrNull('scheduled'),
        unscheduled: j.moneyOrNull('unscheduled'),
      );
  final Money contractValue;
  final Money collected;
  final Money collectedToWallet;
  final Money collectedOffWallet;
  final Money outstanding;
  final Money overdue;
  final Money? scheduled;
  final Money? unscheduled;
}

class FreelanceClient {
  const FreelanceClient({required this.id, required this.name, required this.company, required this.email, required this.phone, required this.notes, required this.archived, required this.tags, required this.projectCount, required this.activeProjects, required this.overdueCount, required this.figures, this.projects = const []});
  factory FreelanceClient.fromJson(Json j) => FreelanceClient(
        id: j.intOr('id'),
        name: j.text('name'),
        company: j.str('company'),
        email: j.str('email'),
        phone: j.str('phone'),
        notes: j.str('notes'),
        archived: j['archivedAt'] != null,
        tags: [for (final t in j.list('tags')) FreelanceTag.fromJson(t)],
        projectCount: j.intOr('projectCount'),
        activeProjects: j.intOr('activeProjects'),
        overdueCount: j.intOr('overdueCount'),
        figures: FreelanceFigures.fromJson(j.objOr('figures')),
        projects: [for (final p in j.list('projects')) FreelanceProject.fromJson(p)],
      );
  final int id;
  final String name;
  final String? company;
  final String? email;
  final String? phone;
  final String? notes;
  final bool archived;
  final List<FreelanceTag> tags;
  final int projectCount;
  final int activeProjects;
  final int overdueCount;
  final FreelanceFigures figures;
  final List<FreelanceProject> projects;
}

class FreelanceProject {
  const FreelanceProject({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.name,
    required this.description,
    required this.serviceType,
    required this.agreedAmount,
    required this.status,
    required this.priority,
    required this.startDate,
    required this.deadline,
    required this.daysToDeadline,
    required this.notes,
    required this.archived,
    required this.tags,
    required this.figures,
    required this.stagesTotal,
    required this.stagesDone,
    required this.progress,
    required this.nextDue,
  });
  factory FreelanceProject.fromJson(Json j) {
    final s = j.objOr('stages');
    final n = j['nextDue'] as Json?;
    return FreelanceProject(
      id: j.intOr('id'),
      clientId: j.intOr('clientId'),
      clientName: j.text('clientName'),
      name: j.text('name'),
      description: j.str('description'),
      serviceType: j.str('serviceType'),
      agreedAmount: j.money('agreedAmount'),
      status: j.text('status'),
      priority: j.text('priority'),
      startDate: j.dayOrNull('startDate'),
      deadline: j.dayOrNull('deadline'),
      daysToDeadline: j.intOrNull('daysToDeadline'),
      notes: j.str('notes'),
      archived: j['archivedAt'] != null,
      tags: [for (final t in j.list('tags')) FreelanceTag.fromJson(t)],
      figures: FreelanceFigures.fromJson(j.objOr('figures')),
      stagesTotal: s.intOr('total'),
      stagesDone: s.intOr('done'),
      progress: j.intOrNull('progress'),
      nextDue: n == null ? null : (date: n.day('dueDate'), remaining: n.money('remaining')),
    );
  }
  final int id;
  final int clientId;
  final String clientName;
  final String name;
  final String? description;
  final String? serviceType;
  final Money agreedAmount;
  final String status;
  final String priority;
  final DateTime? startDate;
  final DateTime? deadline;
  final int? daysToDeadline;
  final String? notes;
  final bool archived;
  final List<FreelanceTag> tags;
  final FreelanceFigures figures;
  final int stagesTotal;
  final int stagesDone;
  final int? progress;
  final ({DateTime date, Money remaining})? nextDue;
}

class FreelanceStage {
  const FreelanceStage({required this.id, required this.name, required this.description, required this.status, required this.startDate, required this.dueDate, required this.completedAt, required this.notes});
  factory FreelanceStage.fromJson(Json j) => FreelanceStage(id: j.intOr('id'), name: j.text('name'), description: j.str('description'), status: j.text('status'), startDate: j.dayOrNull('startDate'), dueDate: j.dayOrNull('dueDate'), completedAt: j.dayOrNull('completedAt'), notes: j.str('notes'));
  final int id;
  final String name;
  final String? description;
  final String status;
  final DateTime? startDate;
  final DateTime? dueDate;
  final DateTime? completedAt;
  final String? notes;
}

class FreelanceObligation {
  const FreelanceObligation({required this.id, required this.projectId, required this.projectName, required this.clientName, required this.stageId, required this.stageName, required this.description, required this.amount, required this.dueDate, required this.notes, required this.cancelReason, required this.collected, required this.remaining, required this.status, required this.daysOverdue});
  factory FreelanceObligation.fromJson(Json j) => FreelanceObligation(
        id: j.intOr('id'),
        projectId: j.intOr('projectId'),
        projectName: j.text('projectName'),
        clientName: j.text('clientName'),
        stageId: j.intOrNull('stageId'),
        stageName: j.str('stageName'),
        description: j.text('description'),
        amount: j.money('amount'),
        dueDate: j.day('dueDate'),
        notes: j.str('notes'),
        cancelReason: j.str('cancelReason'),
        collected: j.money('collected'),
        remaining: j.money('remaining'),
        status: j.text('status'),
        daysOverdue: j.intOr('daysOverdue'),
      );
  final int id;
  final int projectId;
  final String projectName;
  final String clientName;
  final int? stageId;
  final String? stageName;
  final String description;
  final Money amount;
  final DateTime dueDate;
  final String? notes;
  final String? cancelReason;
  final Money collected;
  final Money remaining;
  final String status;
  final int daysOverdue;

  bool get open => status != 'paid' && status != 'cancelled';
}

class FreelanceReceipt {
  const FreelanceReceipt({required this.id, required this.obligationId, required this.amount, required this.date, required this.method, required this.walletName, required this.incomeSourceName, required this.notes, required this.reversed, required this.reversalReason});
  factory FreelanceReceipt.fromJson(Json j) => FreelanceReceipt(
        id: j.intOr('id'),
        obligationId: j.intOrNull('obligationId'),
        amount: j.money('amount'),
        date: j.day('date'),
        method: j.text('method'),
        walletName: j.str('walletName'),
        incomeSourceName: j.str('incomeSourceName'),
        notes: j.str('notes'),
        reversed: j['reversedAt'] != null,
        reversalReason: j.str('reversalReason'),
      );
  final int id;
  final int? obligationId;
  final Money amount;
  final DateTime date;
  final String method;
  final String? walletName;
  final String? incomeSourceName;
  final String? notes;
  final bool reversed;
  final String? reversalReason;
}

class FreelanceEvent {
  const FreelanceEvent({required this.kind, required this.projectName, required this.at});
  factory FreelanceEvent.fromJson(Json j) => FreelanceEvent(kind: j.text('kind'), projectName: j.str('projectName'), at: j.time('createdAt'));
  final String kind;
  final String? projectName;
  final DateTime at;
}

class FreelanceProjectDetail {
  const FreelanceProjectDetail({required this.project, required this.stages, required this.obligations, required this.receipts, required this.events});
  factory FreelanceProjectDetail.fromJson(Json j) => FreelanceProjectDetail(
        project: FreelanceProject.fromJson(j),
        stages: [for (final s in j.list('stagesList')) FreelanceStage.fromJson(s)],
        obligations: [for (final o in j.list('obligations')) FreelanceObligation.fromJson(o)],
        receipts: [for (final r in j.list('receipts')) FreelanceReceipt.fromJson(r)],
        events: [for (final e in j.list('events')) FreelanceEvent.fromJson(e)],
      );
  final FreelanceProject project;
  final List<FreelanceStage> stages;
  final List<FreelanceObligation> obligations;
  final List<FreelanceReceipt> receipts;
  final List<FreelanceEvent> events;
}

class FreelanceOverview {
  const FreelanceOverview({required this.kpis, required this.activeProjects, required this.overdueCount, required this.monthly, required this.overdue, required this.upcoming, required this.deadlines, required this.recent});
  factory FreelanceOverview.fromJson(Json j) {
    final k = j.objOr('kpis');
    return FreelanceOverview(
      kpis: FreelanceFigures.fromJson(k),
      activeProjects: k.intOr('activeProjects'),
      overdueCount: k.intOr('overdueCount'),
      monthly: [for (final m in j.list('monthly')) (month: m.text('month'), collected: m.money('collected'))],
      overdue: [for (final o in j.list('overdue')) FreelanceObligation.fromJson(o)],
      upcoming: [for (final o in j.list('upcoming')) FreelanceObligation.fromJson(o)],
      deadlines: [for (final p in j.list('deadlines')) FreelanceProject.fromJson(p)],
      recent: [for (final e in j.list('recent')) FreelanceEvent.fromJson(e)],
    );
  }
  final FreelanceFigures kpis;
  final int activeProjects;
  final int overdueCount;
  final List<({String month, Money collected})> monthly;
  final List<FreelanceObligation> overdue;
  final List<FreelanceObligation> upcoming;
  final List<FreelanceProject> deadlines;
  final List<FreelanceEvent> recent;
}

class FreelanceDeletion {
  const FreelanceDeletion({required this.projects, required this.obligations, required this.receipts, required this.walletIncome});
  factory FreelanceDeletion.fromJson(Json j) => FreelanceDeletion(
        projects: j.intOr('projects'),
        obligations: j.intOr('obligations'),
        receipts: j.intOr('receipts'),
        walletIncome: [for (final w in j.list('walletIncome')) (wallet: w.text('walletName'), amount: w.money('amount'), currency: w.text('currency', 'EGP'))],
      );
  final int projects;
  final int obligations;
  final int receipts;
  final List<({String wallet, Money amount, String currency})> walletIncome;
}

class FreelanceRepository extends ServerRepo {
  const FreelanceRepository(super.api);

  Future<FreelanceOverview> overview() async => FreelanceOverview.fromJson(await fetchObj('/freelance/overview'));

  Future<List<FreelanceClient>> clients() async => [for (final c in await fetchList('/freelance/clients')) FreelanceClient.fromJson(c)];

  Future<FreelanceClient> client(int id) async => FreelanceClient.fromJson(await fetchObj('/freelance/clients/$id'));

  Future<int> saveClient(int? id, Json body) async => ((id == null ? await post('/freelance/clients', body) : await put('/freelance/clients/$id', body)) as Json).intOr('id');

  Future<void> archiveClient(int id, bool archive) => post('/freelance/clients/$id/${archive ? 'archive' : 'restore'}');

  Future<FreelanceDeletion> clientDeletion(int id) async => FreelanceDeletion.fromJson(await fetchObj('/freelance/clients/$id/deletion'));

  Future<void> deleteClient(int id) => delete('/freelance/clients/$id');

  Future<List<FreelanceProject>> projects() async => [for (final p in await fetchList('/freelance/projects')) FreelanceProject.fromJson(p)];

  Future<FreelanceProjectDetail> project(int id) async => FreelanceProjectDetail.fromJson(await fetchObj('/freelance/projects/$id'));

  Future<int> saveProject(int? id, Json body) async => ((id == null ? await post('/freelance/projects', body) : await put('/freelance/projects/$id', body)) as Json).intOr('id');

  Future<void> archiveProject(int id, bool archive) => post('/freelance/projects/$id/${archive ? 'archive' : 'restore'}');

  Future<void> addStage(int projectId, Json body) => post('/freelance/projects/$projectId/stages', body);

  Future<void> updateStage(int stageId, Json body) => put('/freelance/stages/$stageId', body);

  Future<void> reorderStages(int projectId, List<int> ids) => put('/freelance/projects/$projectId/stages/order', {'stageIds': ids});

  Future<void> addObligation(int projectId, Json body) => post('/freelance/projects/$projectId/obligations', body);

  Future<void> updateObligation(int id, Json body) => put('/freelance/obligations/$id', body);

  Future<void> cancelObligation(int id, String reason) => post('/freelance/obligations/$id/cancel', {'reason': reason});

  Future<void> reopenObligation(int id) => post('/freelance/obligations/$id/reopen');

  Future<void> recordReceipt(int projectId, Json body) => post('/freelance/projects/$projectId/receipts', {...body, 'requestId': ApiClient.requestId()});

  Future<void> reverseReceipt(int id, String reason) => post('/freelance/receipts/$id/reverse', {'reason': reason});

  Future<List<FreelanceTag>> tags() async => [for (final t in await fetchList('/freelance/tags')) FreelanceTag.fromJson(t)];

  Future<void> saveTag(int? id, {required String name, String? color}) => id == null ? post('/freelance/tags', {'name': name, 'color': color}) : put('/freelance/tags/$id', {'name': name, 'color': color});

  Future<void> deleteTag(int id) => delete('/freelance/tags/$id');
}
