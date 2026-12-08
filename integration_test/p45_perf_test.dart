import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/features/wealth/kit.dart' show LineChart;
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// Frame timings and load times of the P4 / P5 screens on a real phone, in
/// profile mode, against the laptop's local API (development account, read only):
///   `flutter drive --profile --flavor direct --driver=test_driver/perf_driver.dart --target=integration_test/p45_perf_test.dart -d DEVICE_ID`
/// Per screen: the time from the tap until the server's figures show, then the
/// engine's FrameTiming while the screen is scrolled (and its chart inspected).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('P4 / P5 screens: load time and frames', (tester) async {
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> batch) => timings.addAll(batch);
    double ms(Duration d) => d.inMicroseconds / 1000;
    const budget = 1000 / 60;
    Map<String, Object> summarize(List<FrameTiming> frames) {
      Map<String, double> stats(List<double> v) {
        final s = [...v]..sort();
        double at(double q) => s.isEmpty ? 0 : s[((s.length - 1) * q).round()];
        double r(double x) => (x * 10).roundToDouble() / 10;
        return {'avg': r(s.isEmpty ? 0 : s.reduce((a, b) => a + b) / s.length), 'p90': r(at(0.9)), 'worst': r(s.isEmpty ? 0 : s.last)};
      }

      final slow = frames.where((t) => ms(t.buildDuration) > budget || ms(t.rasterDuration) > budget).length;
      return {
        'frames': frames.length,
        'build_ms': stats(frames.map((t) => ms(t.buildDuration)).toList()),
        'raster_ms': stats(frames.map((t) => ms(t.rasterDuration)).toList()),
        'over_16.7ms': slow,
      };
    }

    final report = <String, Object>{};

    tester.testTextInput.register();
    const persistence = SecureCookiePersistence();
    await persistence.write({});
    await tester.pumpWidget(MallyApp(repositories: AppRepositories.api(persistence: persistence)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.enterText(find.byType(TextField).at(0), 'flutter.dev@mally.test');
    await tester.enterText(find.byType(TextField).at(1), 'FlutterDev2026');
    await tester.tap(find.byType(PrimaryButton));
    for (var i = 0; i < 80 && find.text('إجمالي أرصدة المحافظ').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    SchedulerBinding.instance.addTimingsCallback(collect);

    Future<void> screen(String key, String label, String loaded) async {
      await tester.tap(find.text('المزيد'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 120 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final start = timings.length;
      final watch = Stopwatch()..start();
      await tester.tap(find.text(label).hitTestable().last);
      while (find.text(loaded).evaluate().isEmpty && watch.elapsed < const Duration(seconds: 20)) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final loadMs = watch.elapsedMilliseconds;
      expect(find.text(loaded), findsWidgets, reason: label);
      await tester.pumpAndSettle();
      final list = find.byType(Scrollable).last;
      for (var i = 0; i < 2; i++) {
        await tester.fling(list, const Offset(0, -900), 2600);
        await tester.pumpAndSettle();
        await tester.fling(list, const Offset(0, 900), 2600);
        await tester.pumpAndSettle();
      }
      final chart = find.byType(LineChart).hitTestable();
      if (chart.evaluate().isNotEmpty) {
        await tester.drag(chart.first, const Offset(-250, 0));
        await tester.pumpAndSettle();
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final s = {'load_ms': loadMs, ...summarize(timings.sublist(start))};
      report[key] = s;
      // ignore: avoid_print
      print('PERF $key: $s');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await screen('net_worth', 'صافي الثروة', 'إجمالي الأصول');
    await screen('investments', 'الاستثمارات', 'القيمة الحالية');
    await screen('gold', 'الذهب والفضة', 'متوسط تكلفة الجرام');
    await screen('certificates', 'الشهادات والودائع', 'الأصل المحتفظ به');
    await screen('assets', 'الأصول والممتلكات', 'أقساط الأصول المتبقية');
    await screen('zakat', 'الزكاة', 'الزكاة التقديرية المستحقة');
    await screen('insights', 'الذكاء المالي', 'التحليلات');
    await screen('forecast', 'توقع التدفق النقدي', 'موثوقية التوقع');
    await screen('health', 'الصحة المالية', 'مؤشر الصحة المالية');
    await screen('alerts', 'التنبيهات الذكية', 'تخصيص التنبيهات');
    SchedulerBinding.instance.removeTimingsCallback(collect);

    report['all'] = summarize(timings);
    binding.reportData = report;
    // ignore: avoid_print
    print('PERF all: ${report['all']}');
    expect(timings, isNotEmpty);
  });
}
