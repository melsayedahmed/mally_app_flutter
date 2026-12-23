import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/app_lock_gate.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/core/security/app_lock.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart';
import 'parity_fakes.dart';

/// A lock whose phone prompt, storage and clock are the test's.
class FakeLock {
  FakeLock({String? stored, this.canAsk = true}) : flag = stored;

  String? flag;
  bool canAsk;
  bool answer = true;
  int prompts = 0;
  DateTime now = DateTime(2026, 12, 14, 10);

  late final lock = AppLock(
    available: () async => canAsk,
    authenticate: (title, subtitle) async {
      prompts++;
      return answer;
    },
    readFlag: () async => flag,
    writeFlag: (on) async => flag = on ? '1' : null,
    clock: () => now,
  );
}

Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });
  setUp(() => FileActions.instance = FakeFiles());

  group('AppLock', () {
    test('off by default; on from storage opens locked', () async {
      final off = FakeLock();
      await off.lock.load();
      expect([off.lock.enabled.value, off.lock.locked.value], [false, false]);

      final on = FakeLock(stored: '1');
      await on.lock.load();
      expect([on.lock.enabled.value, on.lock.locked.value], [true, true]);
      expect(await on.lock.unlock(title: 't', subtitle: 's'), isTrue);
      expect(on.lock.locked.value, isFalse);
    });

    test('turning on needs a screen lock and a successful prompt; off forgets it', () async {
      final f = FakeLock(canAsk: false);
      await f.lock.load();
      expect(await f.lock.turnOn(title: 't', subtitle: 's'), 'unavailable');
      expect(f.prompts, 0);

      f.canAsk = true;
      f.answer = false;
      expect(await f.lock.turnOn(title: 't', subtitle: 's'), 'cancelled');
      expect([f.lock.enabled.value, f.flag], [false, null]);

      f.answer = true;
      expect(await f.lock.turnOn(title: 't', subtitle: 's'), isNull);
      expect([f.lock.enabled.value, f.flag], [true, '1']);

      await f.lock.turnOff();
      expect([f.lock.enabled.value, f.lock.locked.value, f.flag], [false, false, null]);
    });

    test('back after a minute away locks again; a short trip (share sheet, picker) does not', () async {
      final f = FakeLock(stored: '1');
      await f.lock.load();
      await f.lock.unlock(title: 't', subtitle: 's');

      f.lock.left();
      f.now = f.now.add(const Duration(seconds: 40));
      f.lock.returned();
      expect(f.lock.locked.value, isFalse);

      f.lock.left();
      f.now = f.now.add(const Duration(minutes: 1));
      f.lock.returned();
      expect(f.lock.locked.value, isTrue);
    });

    test('a failed prompt keeps it locked', () async {
      final f = FakeLock(stored: '1')..answer = false;
      await f.lock.load();
      expect(await f.lock.unlock(title: 't', subtitle: 's'), isFalse);
      expect(f.lock.locked.value, isTrue);
    });
  });

  group('lock screen', () {
    Future<void> pumpGate(WidgetTester tester, FakeLock f, {Future<void> Function()? onSignOut}) async {
      await f.lock.load();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AppLockGate(lock: f.lock, onSignOut: onSignOut ?? () async {}, child: const Scaffold(body: Text('سجلاتك'))),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('asks as soon as it shows; unlocked shows the app', (tester) async {
      final f = FakeLock(stored: '1')..answer = false;
      await pumpGate(tester, f);
      expect(f.prompts, 1);
      expect(find.text('مالي مقفول'), findsOneWidget);
      expect(find.text('سجلاتك').hitTestable(), findsNothing);

      f.answer = true;
      await tester.tap(find.text('افتح بالبصمة'));
      await tester.pumpAndSettle();
      expect(f.prompts, 2);
      expect(find.text('مالي مقفول'), findsNothing);
      expect(find.text('سجلاتك').hitTestable(), findsOneWidget);
    });

    testWidgets('signing out takes a second tap', (tester) async {
      final f = FakeLock(stored: '1')..answer = false;
      var signedOut = 0;
      await pumpGate(tester, f, onSignOut: () async => signedOut++);
      await tester.tap(find.text('تسجيل الخروج'));
      await tester.pumpAndSettle();
      expect(signedOut, 0);
      await tester.tap(find.text('اضغط تاني لتسجيل الخروج (هتحتاج كلمة المرور)'));
      await tester.pumpAndSettle();
      expect(signedOut, 1);
    });

    testWidgets('off: nothing covers the app and nothing is asked', (tester) async {
      final f = FakeLock();
      await pumpGate(tester, f);
      expect(f.prompts, 0);
      expect(find.text('سجلاتك').hitTestable(), findsOneWidget);
    });
  });

  group('«المزيد» › الإعدادات', () {
    Future<void> openMore(WidgetTester tester, FakeLock f) async {
      tester.view.physicalSize = const Size(390 * 3, 820 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MallyApp(repositories: ParityTestRepos().repos, lock: f.lock));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.tap(find.byType(PrimaryButton));
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();
      // «الإعدادات»: the gear at the top of «المزيد».
      await tester.tap(find.byTooltip('الإعدادات'));
      await tester.pumpAndSettle();
      expect(find.text('التطبيق'), findsOneWidget);
      for (var i = 0; i < 200 && find.text('قفل التطبيق بالبصمة').hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('the switch turns the lock on after the prompt, and off with a tap', (tester) async {
      final f = FakeLock();
      await openMore(tester, f);
      expect(find.text('قفل التطبيق بالبصمة').hitTestable(), findsOneWidget);

      await tester.tap(find.text('قفل التطبيق بالبصمة'));
      await tester.pumpAndSettle();
      expect([f.prompts, f.flag, f.lock.enabled.value], [1, '1', true]);
      expect(f.lock.locked.value, isFalse);

      // The confirmation at the bottom goes away first (it may cover the row).
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.tap(find.text('قفل التطبيق بالبصمة').hitTestable());
      await tester.pumpAndSettle();
      expect([f.prompts, f.flag, f.lock.enabled.value], [1, null, false]);
    });

    testWidgets('a phone without a screen lock has no switch', (tester) async {
      final f = FakeLock(canAsk: false);
      await openMore(tester, f);
      expect(find.text('قفل التطبيق بالبصمة'), findsNothing);
    });
  });
}
