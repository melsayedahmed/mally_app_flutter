import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';

import 'helpers.dart';
import 'package:mally/data/dashboard/dashboard_repository.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// The two screens at phone widths, both languages, both themes, every state,
/// with the real Cairo font. Any layout overflow fails the test.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  Future<void> pumpApp(WidgetTester tester, {double width = 390, DemoScenario scenario = DemoScenario.data, bool reduceMotion = false, Brightness phone = Brightness.dark}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The app follows the phone's light/dark setting.
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    await tester.pumpWidget(MallyApp(repositories: demoRepos(scenario: scenario)));
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2)); // sign-in + the success beat
    await tester.pump(const Duration(seconds: 1)); // the dashboard's (demo) load
    await tester.pumpAndSettle();
  }

  /// Scrolls the dashboard until [finder] is fully on screen.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    testWidgets('sign in → dashboard → sign out at ${width.toInt()} dp (AR dark, then EN light)', (tester) async {
      await pumpApp(tester, width: width);
      expect(find.text('تسجيل الدخول'), findsOneWidget);

      // Empty submit: the web's field errors.
      await tester.tap(find.byType(PrimaryButton));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب'), findsNWidgets(2));

      await signIn(tester);
      expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget);
      expect(find.text('48,250.75'), findsOneWidget); // counted up to the exact amount

      // Privacy hides every amount.
      await tester.tap(find.byTooltip('إخفاء المبالغ'));
      await tester.pumpAndSettle();
      expect(find.text('48,250.75'), findsNothing);
      await tester.tap(find.byTooltip('إظهار المبالغ'));
      await tester.pumpAndSettle();

      // Money first: the activity is grouped by day; the journey comes last; nothing says "later".
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.text('أمس'), findsOneWidget);
      expect(find.text('يُضاف في مرحلة لاحقة.'), findsNothing);
      // Global search sits in the header from 360 dp (narrower: in «المزيد»).
      expect(find.byTooltip('بحث'), width >= 360 ? findsOneWidget : findsNothing);
      await reveal(tester, find.text('رحلتي المالية'));

      // English + light from the demo notice's review switches, at the end of the page.
      await reveal(tester, find.text('EN'));
      await tester.tap(find.text('EN'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Theme: Light'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(find.text('Total wallet balances'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      await reveal(tester, find.text('My financial journey'));

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      // Signing out is in «الإعدادات» (the gear at the top of «المزيد»), at its end.
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Sign out'), 200, scrollable: find.byType(Scrollable).last);
      // Past the bottom bar that floats over the list's end.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last); // confirm
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, sign in to follow your money'), findsOneWidget);
    });
  }

  testWidgets('swiping the card changes the month; figures show at once after the first load', (tester) async {
    await pumpApp(tester);
    await signIn(tester);
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    const arabicMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    expect(find.text('اسحب لتغيير الشهر'), findsOneWidget);
    final card = find.text('إجمالي أرصدة المحافظ');

    // No month after the current one.
    await tester.fling(card, const Offset(300, 0), 1500); // RTL: the finger to the right brings the later month
    await tester.pumpAndSettle();
    expect(find.text('${arabicMonths[now.month - 1]} ${now.year}'), findsOneWidget);

    await tester.fling(card, const Offset(-300, 0), 1500); // RTL: the finger to the left brings the earlier month (it lies to the right)
    await tester.pump();
    expect(find.text('${arabicMonths[previous.month - 1]} ${previous.year}'), findsOneWidget); // the pill moves at once
    await tester.pump(const Duration(milliseconds: 400)); // the demo load
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('21,380.00'), findsOneWidget); // no count-up: the exact figure right away
    await tester.pumpAndSettle();
    expect(find.text('اسحب لتغيير الشهر'), findsNothing);
    expect(find.text('14,830.40'), findsNothing);
  });

  testWidgets('light phone: the app opens light', (tester) async {
    await pumpApp(tester, phone: Brightness.light, width: 360);
    await signIn(tester);
    await reveal(tester, find.byTooltip('المظهر: داكن'));
  });

  testWidgets('empty account: the welcome state, no figures', (tester) async {
    await pumpApp(tester, scenario: DemoScenario.empty, width: 320);
    await signIn(tester);
    expect(find.text('مرحباً بك في مالي'), findsOneWidget);
    expect(find.text('إجمالي أرصدة المحافظ'), findsNothing);
  });

  testWidgets('load failure: the error state, and retry tries again', (tester) async {
    await pumpApp(tester, scenario: DemoScenario.error, width: 320);
    await signIn(tester);
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('تعذر تحميل البيانات'), findsNothing); // back to loading
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
  });

  testWidgets('reduced motion: the figures show at once, nothing loops', (tester) async {
    await pumpApp(tester, reduceMotion: true);
    await signIn(tester);
    expect(find.text('48,250.75'), findsOneWidget);
    // pumpAndSettle returned: no endless animation is running on the dashboard.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
