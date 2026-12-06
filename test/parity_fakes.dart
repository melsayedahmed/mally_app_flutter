import 'dart:convert';
import 'dart:io';

import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/data/parity_repos.dart';

import 'p45_fakes.dart';

/// The web-parity screens answered from fixtures: responses of the real local
/// API (test/fixtures/parity, captured from the development accounts), so every
/// shape is the server's own. Writes are recorded in [calls], never sent.
dynamic parityFixture(String name) => jsonDecode(File('test/fixtures/parity/$name.json').readAsStringSync());

class FixtureApi extends ApiClient {
  FixtureApi() : super(baseUrl: Uri.parse('http://fixture.test'), cookies: CookieStore(MemoryCookiePersistence()));

  /// "GET /path" → the answer (or a function of the query and body).
  final routes = <String, Object? Function(Map<String, Object?>? query, Object? body)>{};

  /// Every call: (method path, query, body).
  final calls = <(String, Map<String, Object?>?, Object?)>[];

  void route(String path, String fixture) => routes['GET $path'] = (_, _) => parityFixture(fixture);

  Iterable<(String, Map<String, Object?>?, Object?)> writes() => calls.where((c) => !c.$1.startsWith('GET '));

  @override
  Future<dynamic> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    final key = '$method ${path.split('?').first}';
    calls.add((key, query, body));
    final r = routes[key];
    if (r != null) return r(query, body);
    if (method == 'GET') throw const ApiException(status: 404, code: 'NOT_FOUND', message: 'المسار غير موجود');
    return const <String, Object?>{};
  }

  @override
  Future<dynamic> upload(String path, List<int> bytes, {Map<String, Object?>? query, Duration timeout = const Duration(seconds: 90)}) => send('POST', path, query: query, body: {'bytes': bytes.length});

  @override
  Future<DownloadedFile> download(String path, {Map<String, Object?>? query, Duration timeout = const Duration(seconds: 90)}) async {
    calls.add(('DOWNLOAD $path', query, null));
    throw const ApiException(status: 404, code: 'NOT_FOUND', message: 'لا يوجد ملف');
  }
}

/// P4/P5 fakes plus every parity module on a [FixtureApi] with the captured answers.
class ParityTestRepos {
  ParityTestRepos() {
    final base = P45Repos();
    script = base.script;
    wealth = base.wealth;
    api = FixtureApi();
    final r = base.repos;
    repos = AppRepositories(
      auth: r.auth,
      dashboard: r.dashboard,
      transactions: r.transactions,
      onboarding: r.onboarding,
      notifications: r.notifications,
      wallets: r.wallets,
      writes: r.writes,
      search: r.search,
      settlements: r.settlements,
      cards: r.cards,
      installments: r.installments,
      associations: r.associations,
      recurring: r.recurring,
      planning: r.planning,
      salary: r.salary,
      calendar: r.calendar,
      reports: r.reports,
      wealth: r.wealth,
      investments: r.investments,
      insights: r.insights,
      parity: ParityRepos(api),
    );
    for (final e in {
      '/account': 'account',
      '/account/sessions': 'sessions',
      '/account/devices': 'devices',
      '/account/mfa': 'mfa',
      '/billing': 'billing',
      '/transfers': 'transfers',
      '/activity': 'activity',
      '/updates': 'updates',
      '/gamification': 'gamification',
      '/gamification/leaderboard': 'leaderboard',
      '/referrals': 'referrals',
      '/ai/status': 'ai_status',
      '/imports': 'imports',
      '/freelance/overview': 'freelance_overview',
      '/freelance/clients': 'freelance_clients',
      '/freelance/projects': 'freelance_projects',
      '/freelance/tags': 'freelance_tags',
      '/investments/intelligence': 'intelligence',
      '/investments/intelligence/scanner': 'scanner',
      '/investments/assets/133/intelligence/signals': 'signals',
      '/investments/assets/133/intelligence': 'asset_intelligence',
      '/investments/intelligence/news': 'news',
      '/investments/portfolios/67/intelligence/risk': 'risk',
      '/investments/portfolios/67/intelligence/decisions': 'decisions',
      '/investments/benchmarks': 'benchmarks',
      '/investments/calendar': 'calendar',
      '/investments/annual-report': 'annual_report',
      '/investments/portfolios/67/performance-report': 'performance',
      '/investments/rewards': 'rewards',
      '/investments/subscriptions/overview': 'subscriptions',
      '/investments/offerings': 'offerings',
      '/investments/rights': 'rights',
      '/strategy-lab/sources': 'lab_sources',
      '/strategy-lab/instruments': 'lab_instruments',
      '/strategy-lab/strategies': 'lab_strategies',
      '/strategy-lab/experiments': 'lab_experiments',
      '/life-events': 'life_overview',
    }.entries) {
      api.route(e.key, e.value);
    }
    final project = parityFixture('freelance_project') as Map<String, dynamic>;
    final client = parityFixture('freelance_client') as Map<String, dynamic>;
    final event = parityFixture('life_event') as Map<String, dynamic>;
    api.route('/freelance/projects/${project['id']}', 'freelance_project');
    api.route('/freelance/clients/${client['id']}', 'freelance_client');
    api.route('/life-events/${event['id']}', 'life_event');
    projectId = project['id'] as int;
    eventId = event['id'] as int;
  }

  late final dynamic script;
  late final FakeWealth wealth;
  late final FixtureApi api;
  late final AppRepositories repos;
  late final int projectId;
  late final int eventId;
}
