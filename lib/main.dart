import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/mally_app.dart';
import 'app/repositories.dart';
import 'core/i18n/strings.dart';
import 'core/crash/crash_reports.dart';
import 'core/push/app_push.dart';
import 'data/dashboard/dashboard_repository.dart';

/// `flutter run` talks to the API at MALLY_API (default: the laptop's local API over USB,
/// after `adb reverse tcp:4000 tcp:4000`). Invented data instead: `--dart-define=MALLY_DATA=demo`
/// (with `MALLY_DEMO_STATE=empty|error` for the other states).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadServerEnglish(rootBundle);
  // Notices outside the app: the background wake handler (off unless built with Firebase settings).
  if (DataSource.fromEnvironment() == DataSource.api) {
    await AppPush.setUp();
    // Crash reports (release builds only; the error's type and stack, never its message).
    await CrashReports.setUp();
  }
  final repositories = DataSource.fromEnvironment() == DataSource.demo ? AppRepositories.demo(scenario: DemoScenario.fromEnvironment()) : AppRepositories.api();
  runApp(MallyApp(repositories: repositories));
}
