import 'package:mally/app/repositories.dart';
import 'package:mally/data/dashboard/dashboard_repository.dart';

/// The demo repositories with short, test-friendly delays.
AppRepositories demoRepos({DemoScenario scenario = DemoScenario.data, Duration dashboardLatency = const Duration(milliseconds: 300), Duration transactionsLatency = const Duration(milliseconds: 200)}) =>
    AppRepositories.demo(scenario: scenario, latency: transactionsLatency, dashboardLatency: dashboardLatency);
