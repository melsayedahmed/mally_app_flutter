import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// P4 and P5 on the phone against the laptop's local API (`adb reverse tcp:4000 tcp:4000`),
/// development account of the local database only: every new screen loads the
/// server's figures, which must agree with the monthly report; nothing is written.
///   flutter test integration_test/p45_device_test.dart --flavor direct -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 15}) async {
    for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(f, findsWidgets);
  }

  testWidgets('P4 and P5 on the real API: wealth, investments, gold, certificates, assets, zakat, intelligence', (tester) async {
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

    Future<void> open(String label, Finder expected) async {
      await tester.tap(find.text('المزيد'));
      await settle(tester, 2);
      for (var i = 0; i < 120 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.tap(find.text(label).hitTestable().last);
      await waitFor(tester, expected);
      await tester.binding.handlePopRoute();
      await settle(tester, 2);
    }

    await open('صافي الثروة', find.text('إجمالي الأصول'));
    await open('الاستثمارات', find.text('القيمة الحالية'));
    await open('الذهب والفضة', find.text('متوسط تكلفة الجرام'));
    await open('الشهادات والودائع', find.text('الأصل المحتفظ به'));
    await open('الأصول والممتلكات', find.text('أقساط الأصول المتبقية'));
    await open('الأهداف الاستثمارية', find.text('المستهدف'));
    await open('الزكاة', find.text('الزكاة التقديرية المستحقة'));
    await open('الذكاء المالي', find.text('التحليلات'));
    await open('توقع التدفق النقدي', find.text('موثوقية التوقع'));
    await open('الصحة المالية', find.text('مؤشر الصحة المالية'));
    await open('التنبيهات الذكية', find.text('تخصيص التنبيهات'));

    // The figures shown are the server's own: net worth = the monthly report's position.
    final now = DateTime.now();
    final n = await repos.insights.netWorth();
    final r = await repos.reports.monthly(now.year, now.month);
    expect(n.netWorth, r.money['netFinancialPosition']);
  });
}
