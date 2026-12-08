import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/features/smart/ai_screen.dart' show AiScreen;
import 'package:mally/features/utilities/utility_screens.dart' show UpdatesScreen;
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// The web-parity modules on the phone against the laptop's local API
/// (`adb reverse tcp:4000 tcp:4000`, development account, local database only):
/// every new screen opens from «المزيد» and shows the server's figures, in
/// Arabic and then in English; nothing is written.
///   flutter test integration_test/parity_device_test.dart --flavor direct -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 20}) async {
    for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(f, findsWidgets);
  }

  testWidgets('parity modules on the real API, Arabic then English', (tester) async {
    tester.testTextInput.register();
    const persistence = SecureCookiePersistence();
    await persistence.write({});
    final repos = AppRepositories.api(persistence: persistence);
    await tester.pumpWidget(MallyApp(repositories: repos));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'flutter.dev@mally.test');
    await tester.enterText(find.byType(TextField).at(1), 'FlutterDev2026');
    await tester.tap(find.byType(PrimaryButton));
    await waitFor(tester, find.text('إجمالي أرصدة المحافظ'));
    // ignore: avoid_print
    print('STEP signed in');

    Future<void> open(String more, String label, Finder expected) async {
      // ignore: avoid_print
      print('STEP open $label');
      await tester.tap(find.text(more).last);
      await settle(tester, 2);
      for (var i = 0; i < 12; i++) {
        await tester.fling(find.byType(Scrollable).last, const Offset(0, 2000), 4000);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester, 1);
      for (var i = 0; i < 200 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.tap(find.text(label).hitTestable().last);
      await waitFor(tester, expected);
      await settle(tester, 2);
      // Back to «المزيد» — never past it (popping the root would close the app).
      final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
      if (nav.canPop()) await tester.binding.handlePopRoute();
      await settle(tester, 2);
    }

    await open('المزيد', 'الحساب والأمان', find.text('flutter.dev@mally.test'));
    await open('المزيد', 'الاشتراك والخطة', find.text('الحدود والاستخدام'));
    await open('المزيد', 'التحويلات بين المحافظ', find.text('عدد التحويلات'));
    await open('المزيد', 'ذكاء الاستثمار', find.text('أدوات التحليل'));

    // Inside the intelligence hub: IPOs, rights and the Strategy Lab (its sources, strategies, price import).
    Future<void> inHub(String label, Finder expected) async {
      // ignore: avoid_print
      print('STEP hub $label');
      await tester.tap(find.text('المزيد').last);
      await settle(tester, 2);
      for (var i = 0; i < 12; i++) {
        await tester.fling(find.byType(Scrollable).last, const Offset(0, 2000), 4000);
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 200 && find.text('ذكاء الاستثمار').hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.tap(find.text('ذكاء الاستثمار').hitTestable().last);
      await waitFor(tester, find.text('أدوات التحليل'));
      for (var i = 0; i < 200 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.tap(find.text(label).hitTestable().last);
      await waitFor(tester, expected);
      await tester.binding.handlePopRoute();
      await settle(tester, 2);
      await tester.binding.handlePopRoute();
      await settle(tester, 2);
    }

    await inHub('الاكتتابات', find.text('الطروحات'));
    await inHub('حقوق الاكتتاب', find.text('الحقوق'));
    await inHub('معمل الاستراتيجيات', find.text('سجل استيراد الأسعار'));
    await open('المزيد', 'المساعد الذكي', find.byType(AiScreen));
    await open('المزيد', 'العمل الحر', find.text('قيمة التعاقدات'));
    await open('المزيد', 'رحلتي المالية', find.text('أنت هنا'));
    await open('المزيد', 'دعوة الأصدقاء', find.text('كود الدعوة'));
    await open('المزيد', 'استيراد البيانات', find.text('اختيار ملف'));
    await open('المزيد', 'سجل النشاط', find.text('تسجيل دخول'));
    await open('المزيد', 'آخر التحديثات', find.byType(UpdatesScreen));
    await open('المزيد', 'مركز المساعدة', find.text('المحافظ والأرصدة'));
    await open('المزيد', 'دليل الاستخدام', find.text('البداية'));

    // English (LTR): the same screens.
    await tester.tap(find.text("المزيد").last);
    await settle(tester, 2);
    for (var i = 0; i < 200 && find.text('English').hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.tap(find.text('English').hitTestable().last);
    await settle(tester, 2);
    await open('More', 'Account & security', find.text('Account details'));
    await open('More', 'Investment Intelligence', find.text('Analysis tools'));
    await open('More', 'Freelance', find.text('Not income'));
    await open('More', 'Help center', find.text('Wallets and balances'));
    // Back to Arabic for the other tests.
    await tester.tap(find.text("More").last);
    await settle(tester, 2);
    for (var i = 0; i < 200 && find.text('العربية').hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.tap(find.text('العربية').hitTestable().last);
    await settle(tester, 2);

    // The intelligence totals are the investments' own.
    final intel = await repos.parity.invest.intelligence();
    final o = await repos.investments.overview();
    expect(Money.parse((intel['totals'] as Map)['value'] as String), o.value);
  });
}
