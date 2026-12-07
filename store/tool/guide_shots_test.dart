// The user guide's screenshots (assets/guide/{ar,en}/<topic>.jpg), taken from this app — not the web — on the
// web guide's invented demo accounts. A helper starts the web guide capture's throwaway stack (scripts/docs/stack.ts:
// its own temporary database, no keys) seeded by scripts/docs/seed.ts, and writes GUIDE_DATA (API address,
// accounts, record ids, and each topic's page from apps/web/src/features/guide). Then:
//   GUIDE_DATA=<json> GUIDE_OUT=<dir> [GUIDE_ONLY=id,id] flutter test store/tool/guide_shots_test.dart
// Each topic opens its page through the app's own links (openLink), in dark mode at 390×844 @2x, waits for the
// server, and is saved as GUIDE_OUT/<lang>/<topic>.png (converted to JPEG for the bundle). Where the web page is a
// part of an app screen, [steps] opens that part (a filter, a tab, a portfolio's tool). A topic the app has no screen
// for ([notInApp]), or that ends on an error, is reported and keeps its current image. Not part of `flutter test test`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/navigation.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/app/routes.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/i18n/strings.dart' show Tr, loadServerEnglish;
import 'package:mally/core/period/period.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/features/extras/privacy_screen.dart';
import 'package:mally/features/freelance/freelance_screens.dart' show FreelanceTagsScreen;
import 'package:mally/features/notifications/notifications_screen.dart' show NotificationSettingsScreen;
import 'package:mally/ui/shell/bottom_nav.dart';
import 'package:mally/ui/widgets/states.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

typedef Topic = ({String id, String path, bool pro, bool signedOut, bool freshAccount});

/// Web pages the app has no screen for (yet): their guide images stay as they are.
const notInApp = <String>{
  // Every guide topic has its screen in the app now (the last web-only pages were added in features/extras).
};

/// Where the web page is part of an app screen: how to get there from the shell ([open] is the app's own link handler).
typedef Steps = Future<void> Function(WidgetTester t, BuildContext shell, Future<void> Function(String path) open, Future<void> Function(Finder f) tap);
final Map<String, Steps> steps = {
  // The transactions tab, on that kind (its filter chip).
  for (final (id, chip) in const [('income', 'دخل'), ('expenses', 'مصروفات'), ('transfers', 'تحويلات')])
    id: (t, shell, open, tap) async {
      final label = shell.t(chip);
      await open('/transactions');
      await tap(find.text(label).first); // the chip, not the totals row's label ("Expenses" in English)
    },
  // A portfolio's tools in investment intelligence (its card's buttons).
  'intelligence-portfolio': (t, shell, open, tap) async {
    await open('/investments/intelligence');
    await t.drag(find.byType(Scrollable).last, const Offset(0, -420));
  },
  for (final (id, icon) in [('intelligence-risk', LucideIcons.shieldAlert), ('intelligence-trading', LucideIcons.listChecks), ('intelligence-performance', LucideIcons.chartLine), ('thndr-import', LucideIcons.fileInput)])
    id: (t, shell, open, tap) async {
      await open('/investments/intelligence');
      await tap(find.byIcon(icon).first);
    },
  // A stock's analysis: the scanner's first stock.
  'intelligence-stock': (t, shell, open, tap) async {
    await open('/investments/intelligence/scanner');
    await tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_StockSignals').first);
  },
  'intelligence-lab': (t, shell, open, tap) => open('/strategy-lab'),
  'market-data': (t, shell, open, tap) => open('/investments/market-data'),
  'freelance-clients': (t, shell, open, tap) async {
    final label = shell.t('العملاء');
    await open('/freelance');
    await tap(find.text(label).last);
  },
  // Not awaited: push() completes only when the screen is closed.
  'freelance-tags': (t, shell, open, tap) async => unawaited(Navigator.of(shell).push(MaterialPageRoute<void>(builder: (_) => const FreelanceTagsScreen()))),
  // Not awaited: push() completes only when the screen is closed.
  'notification-settings': (t, shell, open, tap) async => unawaited(Navigator.of(shell).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen()))),
};

Future<void> main() async {
  final data = jsonDecode(File(Platform.environment['GUIDE_DATA']!).readAsStringSync()) as Map<String, dynamic>;
  final out = Platform.environment['GUIDE_OUT']!;
  final only = Platform.environment['GUIDE_ONLY']?.split(',').where((s) => s.isNotEmpty).toSet();
  final api = Uri.parse(data['api'] as String);
  final password = data['password'] as String;
  final accounts = data['accounts'] as Map<String, dynamic>;
  final topics = [
    for (final t in data['topics'] as List)
      (id: t['id'] as String, path: t['path'] as String, pro: t['pro'] as bool, signedOut: t['signedOut'] as bool, freshAccount: t['freshAccount'] as bool),
  ];

  setUpAll(() async {
    HttpOverrides.global = null; // the real throwaway API
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
    final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
    await lucide.load();
    final material = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await material.load();
    final mono = FontLoader('monospace')..addFont(rootBundle.load('assets/fonts/Cairo-600.ttf'));
    await mono.load();
  });

  /// Real time for the server (runAsync) and frames for the app, in small steps.
  Future<void> step(WidgetTester t) async {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 60));
  }

  bool loading() =>
      find.byType(SkeletonBox).evaluate().isNotEmpty ||
      find.byType(Shimmer).evaluate().isNotEmpty ||
      find.byType(CircularProgressIndicator).evaluate().isNotEmpty ||
      find.byType(LinearProgressIndicator).evaluate().isNotEmpty;

  /// Until nothing is loading (at least [min] steps; at most [max]), then a moment for entrances.
  Future<void> settle(WidgetTester t, {int min = 12, int max = 220}) async {
    for (var i = 0; i < max; i++) {
      await step(t);
      if (i >= min && !loading()) break;
    }
    for (var i = 0; i < 14; i++) {
      await step(t);
    }
  }

  Future<Uint8List> capture(WidgetTester t, GlobalKey key) async {
    final bytes = await t.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    return bytes!;
  }

  /// The month the pages open on: in the first days of a month the demo's current month is nearly empty, so the
  /// previous one (as the web capture does).
  MonthPeriod? shotPeriod() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 2));
    if (now.day >= 10) return null;
    return MonthPeriod.of(DateTime(now.year, now.month - 1));
  }

  testWidgets('guide screenshots', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.runAsync(() => loadServerEnglish(rootBundle));
    final report = <String>[];

    for (final lang in ['ar', 'en']) {
      final sessions = <String, AppRepositories>{};
      Future<AppRepositories> session(String account) async {
        final existing = sessions[account];
        if (existing != null) return existing;
        final repos = AppRepositories.api(baseUrl: api, persistence: MemoryCookiePersistence(), offline: null);
        await tester.runAsync(() => repos.auth.signIn(email: accounts[account]['email'] as String, password: password));
        return sessions[account] = repos;
      }

      for (final topic in topics) {
        if (only != null && !only.contains(topic.id)) continue;
        if (notInApp.contains(topic.id)) {
          report.add('$lang ${topic.id}: NOT IN APP (kept)');
          continue;
        }
        final account = '$lang${topic.pro ? '-pro' : ''}';
        final ids = (accounts[account]['ids'] as Map<String, dynamic>?) ?? const {};
        var missing = false;
        final path = topic.path.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
          final id = ids[m[1]];
          if (id == null) missing = true;
          return '$id';
        });
        if (missing) {
          report.add('$lang ${topic.id}: SKIPPED (no demo record for ${topic.path})');
          continue;
        }
        try {
          final AppRepositories repos;
          if (topic.signedOut) {
            repos = AppRepositories.api(baseUrl: api, persistence: MemoryCookiePersistence(), offline: null);
          } else if (topic.freshAccount) {
            repos = AppRepositories.api(baseUrl: api, persistence: MemoryCookiePersistence(), offline: null);
            final stamp = DateTime.now().millisecondsSinceEpoch;
            await tester.runAsync(() => repos.auth.register(email: 'guide.app.new.$lang.$stamp@example.com', phone: '0109${'$stamp'.substring('$stamp'.length - 7)}', password: password, confirmPassword: password, language: lang));
          } else {
            repos = await session(account);
          }
          final key = GlobalKey();
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(RepaintBoundary(key: key, child: MallyApp(key: ValueKey('$lang-${topic.id}'), repositories: repos)));
          await step(tester);
          final settings = SettingsScope.of(tester.element(find.byType(MaterialApp).first));
          settings.locale.value = Locale(lang);
          await settle(tester);

          if (topic.signedOut) {
            final nav = Navigator.of(tester.element(find.byType(Scaffold).first));
            if (topic.path == '/privacy') {
              unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen())));
            } else if (topic.path == '/register') {
              unawaited(nav.pushNamed(AppRoutes.register));
            } else {
              report.add('$lang ${topic.id}: NOT IN APP (${topic.path} opens the website)');
              continue;
            }
            await settle(tester);
          } else if (!topic.freshAccount) {
            final nav = find.byType(MallyBottomNav);
            if (nav.evaluate().isEmpty) throw StateError('not signed in (no bottom bar)');
            final ctx = tester.element(nav.first);
            final period = shotPeriod();
            if (period != null) ShellNavigation.maybeOf(ctx)?.period.value = period;
            await settle(tester, min: 4);
            final before = find.byType(SnackBar).evaluate().length;
            // Not awaited: a pushed page's future ends when it is closed.
            Future<void> open(String p) async {
              openLink(ctx, p);
              await settle(tester);
            }

            Future<void> tap(Finder f) async {
              if (f.evaluate().isEmpty) throw StateError('nothing to tap: $f');
              await tester.ensureVisible(f);
              await tester.pump(const Duration(milliseconds: 300));
              await tester.tap(f, warnIfMissed: false);
              await settle(tester);
            }

            final custom = steps[topic.id];
            if (custom != null) {
              await custom(tester, ctx, open, tap);
              await settle(tester, min: 4);
            } else if (!(topic.path == '/app' || topic.path == '/')) {
              await open(path);
            }
            if (find.byType(SnackBar).evaluate().length > before) {
              report.add('$lang ${topic.id}: NOT IN APP ($path)');
              continue;
            }
          }
          final errors = find.byWidgetPredicate((w) => w is StateMessage && w.tone == StateTone.error);
          if (errors.evaluate().isNotEmpty) {
            report.add('$lang ${topic.id}: ERROR SCREEN ($path)');
            continue;
          }
          final png = await capture(tester, key);
          File('$out/$lang/${topic.id}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png);
          report.add('$lang ${topic.id}: ok ($path)');
        } catch (e) {
          report.add('$lang ${topic.id}: FAILED $e');
        }
        File('$out/report.txt')
          ..createSync(recursive: true)
          ..writeAsStringSync(report.join('\n'));
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2)); // the requests' timeout timers
    File('$out/report.txt').writeAsStringSync(report.join('\n'));
  }, timeout: const Timeout(Duration(hours: 2)));
}
