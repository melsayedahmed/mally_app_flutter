import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../server_repo.dart';

// ---------------------------------------------------------------- progress (gamification)

/// «رحلتك المالية» (web ProgressPage): level and XP, the streak, the monthly
/// league, challenges, achievements, savings goals and the monthly review —
/// all worked out by the server from what you record.
class ProgressOverview {
  const ProgressOverview(this.j);
  final Json j;

  Json get level => j.objOr('level');
  Json get milestone => j.objOr('milestone');
  Json get streak => j.objOr('streak');
  Json? get league => j['league'] as Json?;
  String get visibility => j.text('visibility', 'public');
  Json? get pendingLevelUp => j['pendingLevelUp'] as Json?;
  List<Json> get recentXp => j.list('recentXp');
  List<Json> get challenges => j.list('challenges');
  List<Json> get lockedChallenges => j.list('lockedChallenges');
  List<Json> get achievements => j.list('achievements');
  Json get goals => j.objOr('goals');
  List<String> get reviewedMonths => j.strings('reviewedMonths');
}

class ProgressRepository extends ServerRepo {
  const ProgressRepository(super.api);

  Future<ProgressOverview> overview() async => ProgressOverview(await fetchObj('/gamification'));

  /// A page of the points ledger (newest first): `items`, `nextCursor` (null: no more), `totalXp` of everything matching.
  Future<Json> xp({String? category, String? from, String? to, int? before}) =>
      fetchObj('/gamification/xp', query: {'category': category, 'from': from, 'to': to, 'before': before, 'limit': 30});

  /// This month's leaderboard: your league, or everyone (`all`).
  Future<Json> leaderboard({String scope = 'league'}) => fetchObj('/gamification/leaderboard', query: {'scope': scope});

  Future<void> setVisibility(String visibility) => put('/gamification/settings', {'leaderboardVisibility': visibility});

  Future<void> setGoals({String? monthly, String? emergency}) => put('/gamification/goals', {'monthlySavingsTarget': monthly, 'emergencyFundTarget': emergency});

  Future<void> completeReview(int year, int month) => post('/gamification/reviews/monthly', {'year': year, 'month': month});

  Future<void> levelUpSeen() => post('/gamification/level-up/seen');

  /// «السلسلة»: the streak, its goals and the active days of [month] (YYYY-MM; this month when null).
  Future<StreakDetail> streak({String? month}) async => StreakDetail(await fetchObj('/gamification/streak', query: {'month': month}));
}

/// The streak page's figures (web StreakDetail), all the server's.
class StreakDetail {
  const StreakDetail(this.j);
  final Json j;

  int get current => j.intOr('current');
  int get best => j.intOr('best');
  bool get activeToday => j['activeToday'] == true;
  String get month => j.text('month', '');
  Set<String> get activeDays => j.strings('activeDays').toSet();
  int get totalActiveDays => j.intOr('totalActiveDays');
  String? get firstActiveDay => j['firstActiveDay'] as String?;

  /// Each goal in days, whether the current run got there, and the points it awards (null: none).
  List<({int days, bool reached, int? xp})> get goals => [for (final g in j.list('goals')) (days: g.intOr('days'), reached: g['reached'] == true, xp: g['xp'] as int?)];
}

// ---------------------------------------------------------------- referrals

class ReferralsRepository extends ServerRepo {
  const ReferralsRepository(super.api);

  Future<Json> overview() => fetchObj('/referrals');

  Future<Json> leaderboard() => fetchObj('/referrals/leaderboard');

  Future<void> setHidden(bool hidden) => put('/referrals/settings', {'leaderboardHidden': hidden});
}

// ---------------------------------------------------------------- life events

const lifeTemplateLabels = {
  'marriage': 'الزواج',
  'home_purchase': 'شراء شقة أو منزل',
  'home_furnishing': 'تأثيث المنزل',
  'home_renovation': 'تجديد المنزل',
  'car': 'شراء سيارة',
  'travel': 'السفر',
  'business': 'بدء مشروع',
  'custom': 'مناسبة أخرى',
};
const lifeTemplateItems = {
  'marriage': ['الشبكة', 'المهر', 'قاعة الفرح', 'الفستان والبدلة', 'الأثاث والأجهزة', 'شهر العسل'],
  'home_purchase': ['المقدم', 'التشطيب', 'التسجيل والعمولة', 'النقل'],
  'home_furnishing': ['الأثاث', 'الأجهزة الكهربائية', 'المفروشات', 'أدوات المطبخ'],
  'home_renovation': ['المواد', 'العمالة', 'الدهانات', 'السباكة والكهرباء'],
  'car': ['مقدم السيارة', 'التأمين', 'الترخيص', 'الإكسسوارات'],
  'travel': ['التذاكر', 'الإقامة', 'التأشيرة', 'المصروفات هناك'],
  'business': ['رأس المال', 'المعدات', 'التراخيص', 'التسويق', 'احتياطي التشغيل'],
  'custom': <String>[],
};
const lifeStatusLabels = {'active': 'نشط', 'paused': 'متوقف مؤقتاً', 'completed': 'مكتمل', 'cancelled': 'ملغي'};
const lifeActionsByStatus = {
  'active': ['pause', 'complete', 'cancel'],
  'paused': ['resume', 'complete', 'cancel'],
  'completed': ['reopen'],
  'cancelled': ['reopen'],
};
const lifeActionLabels = {'pause': 'إيقاف مؤقت', 'resume': 'استئناف', 'complete': 'تم تحقيقها', 'cancel': 'إلغاء', 'reopen': 'إعادة فتح'};
const lifePriorityLabels = {'high': 'أولوية عالية', 'medium': 'أولوية متوسطة', 'low': 'أولوية منخفضة'};
const lifeItemPriorityLabels = {'essential': 'أساسي', 'important': 'مهم', 'optional': 'اختياري'};
const lifePaymentMethodLabels = {'cash': 'نقداً', 'bank_transfer': 'تحويل بنكي', 'card': 'بطاقة', 'installment': 'بالتقسيط', 'association': 'من جمعية', 'other': 'طريقة أخرى'};
const lifeEntryLabels = {'contribution': 'ادخار للمناسبة', 'withdrawal': 'سحب من مدخر المناسبة', 'payment': 'دفعة فعلية'};
const lifeStrategyLabels = {'cash': 'شراء نقدي', 'installment': 'مقدم وتقسيط', 'postpone': 'تأجيل الموعد', 'custom': 'خطة بديلة'};

class LifeEventsRepository extends ServerRepo {
  const LifeEventsRepository(super.api);

  Future<Json> overview() => fetchObj('/life-events');

  Future<Json> event(int id) => fetchObj('/life-events/$id');

  Future<int> saveEvent(int? id, Json body) async => ((id == null ? await post('/life-events', body) : await put('/life-events/$id', body)) as Json).intOr('id');

  Future<void> action(int id, String action) => post('/life-events/$id/status', {'action': action});

  Future<void> deleteEvent(int id) => delete('/life-events/$id');

  Future<void> saveItem(int eventId, int? itemId, Json body) => itemId == null ? post('/life-events/$eventId/items', body) : put('/life-events/$eventId/items/$itemId', body);

  Future<void> deleteItem(int eventId, int itemId) => delete('/life-events/$eventId/items/$itemId');

  Future<void> savePlan(int eventId, int? planId, Json body) => planId == null ? post('/life-events/$eventId/plans', body) : put('/life-events/$eventId/plans/$planId', body);

  Future<void> activatePlan(int eventId, int planId) => post('/life-events/$eventId/plans/$planId/activate');

  Future<void> deletePlan(int eventId, int planId) => delete('/life-events/$eventId/plans/$planId');

  Future<void> addEntry(int eventId, Json body) => post('/life-events/$eventId/entries', {...body, 'requestId': ApiClient.requestId()});

  Future<void> deleteEntry(int eventId, int entryId) => delete('/life-events/$eventId/entries/$entryId');
}

// ---------------------------------------------------------------- AI assistant

const aiActionLabels = {
  'record_expense': 'تسجيل مصروف',
  'record_income': 'تسجيل دخل',
  'transfer_money': 'تحويل بين المحافظ',
  'record_debt': 'تسجيل دين عليك',
  'record_loan': 'تسجيل سلفة لشخص',
  'record_debt_repayment': 'سداد دين',
  'record_loan_repayment': 'استلام سداد سلفة',
  'record_card_purchase': 'شراء ببطاقة ائتمان',
  'record_card_repayment': 'سداد بطاقة ائتمان',
};
const aiSuggestedPrompts = ['لخّص وضعي المالي هذا الشهر', 'فين بصرف أكتر من اللازم؟', 'قارن مصروفاتي بالشهر اللي فات', 'إزاي أوفر 10% من دخلي؟', 'هل أنا ماشي على الميزانية؟', 'إيه المصاريف المتكررة الجاية؟'];

class AiStatus {
  const AiStatus({required this.available, required this.consented, required this.model, required this.perDay, required this.questionsToday, required this.maxChars, required this.actionsAvailable, required this.directExecution, this.freeTier = false, this.requiresPro = false});
  factory AiStatus.fromJson(Json j) {
    final l = j.objOr('limits');
    final u = j.objOr('usageToday');
    return AiStatus(
      available: j.flag('available'),
      consented: j.flag('consented'),
      model: j.str('model'),
      perDay: l.intOr('perDay'),
      questionsToday: u.intOr('questions'),
      maxChars: l.intOr('maxQuestionChars', 2000),
      actionsAvailable: j.flag('actionsAvailable'),
      directExecution: j.flag('directExecution'),
      freeTier: j.flag('freeTier'),
      requiresPro: j.flag('requiresPro'),
    );
  }

  /// The assistant is for Pro and this account is not Pro now: earlier conversations stay to read and delete.
  final bool requiresPro;

  /// The provider's free tier: it may use what it receives to improve its products (the consent says so).
  final bool freeTier;
  final bool available;
  final bool consented;
  final String? model;
  final int perDay;
  final int questionsToday;
  final int maxChars;
  final bool actionsAvailable;
  final bool directExecution;
}

class AiMessage {
  const AiMessage({required this.id, required this.role, required this.content, required this.at, required this.meta});
  factory AiMessage.fromJson(Json j) => AiMessage(id: j.intOr('id'), role: j.text('role'), content: j.text('content'), at: j.time('createdAt'), meta: j['meta'] as Json?);
  final int id;
  final String role;
  final String content;
  final DateTime at;

  /// A question back (`clarify`: options) or a prepared operation (`action`: its preview).
  final Json? meta;

  bool get mine => role == 'user';
}

class AiConversation {
  const AiConversation({required this.id, required this.title, required this.messageCount, required this.updatedAt});
  factory AiConversation.fromJson(Json j) => AiConversation(id: j.intOr('id'), title: j.text('title'), messageCount: j.intOr('messageCount'), updatedAt: j.time('updatedAt'));
  final int id;
  final String title;
  final int messageCount;
  final DateTime updatedAt;
}

/// «عم فلوس»: a short comment on each expense a few minutes after it is recorded (the server writes it by rules —
/// no AI — and sends it).
class UncleMoney {
  const UncleMoney({required this.enabled, required this.tone, required this.delayMinutes, required this.dailyCap, required this.sentToday});
  factory UncleMoney.fromJson(Json j) => UncleMoney(
        enabled: j['enabled'] as bool? ?? false,
        tone: j.text('tone').isEmpty ? 'honest' : j.text('tone'),
        delayMinutes: j.intOr('delayMinutes', 3),
        dailyCap: j.intOr('dailyCap', 10),
        sentToday: j.intOr('sentToday'),
      );
  final bool enabled;
  /// gentle / honest / ruthless.
  final String tone;
  final int delayMinutes;
  final int dailyCap;
  final int sentToday;
}

class AiRepository extends ServerRepo {
  const AiRepository(super.api);

  Future<UncleMoney> uncleMoney() async => UncleMoney.fromJson(await fetchObj('/uncle-money'));

  /// On/off and the tone.
  Future<UncleMoney> setUncleMoney({bool? enabled, String? tone}) async =>
      UncleMoney.fromJson(await put('/uncle-money', {'enabled': ?enabled, 'tone': ?tone}) as Json);

  Future<AiStatus> status() async => AiStatus.fromJson(await fetchObj('/ai/status'));

  Future<void> consent() => post('/ai/consent', {'accept': true});

  Future<void> withdrawConsent() => delete('/ai/consent');

  Future<void> setDirectExecution(bool on) => put('/ai/settings', {'directExecution': on});

  /// The figures the assistant answers from (computed by the server, no AI).
  Future<Json> snapshot() => fetchObj('/ai/snapshot');

  Future<List<AiConversation>> conversations() async => [for (final c in await fetchList('/ai/conversations')) AiConversation.fromJson(c)];

  Future<List<AiMessage>> conversation(int id) async => [for (final m in (await fetchObj('/ai/conversations/$id')).list('messages')) AiMessage.fromJson(m)];

  Future<void> deleteConversation(int id) => delete('/ai/conversations/$id');

  Future<void> deleteAll() => delete('/ai/conversations');

  /// Sends the question (with a summary of your figures) to the AI provider; returns both messages.
  Future<({int conversationId, AiMessage question, AiMessage answer})> ask(String question, {int? conversationId, required String requestId}) async {
    final j = await post('/ai/ask', {'question': question, 'conversationId': conversationId, 'requestId': requestId}) as Json;
    return (conversationId: j.intOr('conversationId'), question: AiMessage.fromJson(j.obj('question')), answer: AiMessage.fromJson(j.obj('answer')));
  }

  Future<Json> confirmAction(int id) async => (await post('/ai/actions/$id/confirm')) as Json;

  Future<Json> cancelAction(int id) async => (await post('/ai/actions/$id/cancel')) as Json;
}

/// Money in a loosely typed answer.
Money? moneyIn(Json j, String key) => j[key] == null ? null : Money.parse('${j[key]}');
