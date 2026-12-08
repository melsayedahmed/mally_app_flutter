import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/features/transactions/widgets/tx_row.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// Frame timings on a real phone, in profile mode:
///   `flutter drive --profile --flavor direct --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart -d DEVICE_ID`
/// Records the engine's own FrameTiming (UI-thread build time, raster time)
/// for every frame, per phase: sign-in → dashboard (transition, entrance,
/// count-up), scrolling (flings up and down), interactions (privacy,
/// swiping between months), «العمليات» (open, scroll, a chip, a record's details). The summary is printed and written to build/integration_response_data.json.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in and use the dashboard', (tester) async {
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> batch) => timings.addAll(batch);
    final phases = <String, List<FrameTiming>>{};
    double ms(Duration d) => d.inMicroseconds / 1000;
    const budget = 1000 / 60; // ms per frame at 60 Hz
    Map<String, Object> summarize(List<FrameTiming> frames) {
      Map<String, double> stats(List<double> v) {
        final s = [...v]..sort();
        double at(double q) => s.isEmpty ? 0 : s[((s.length - 1) * q).round()];
        double r(double x) => (x * 10).roundToDouble() / 10;
        return {'avg': r(s.isEmpty ? 0 : s.reduce((a, b) => a + b) / s.length), 'p90': r(at(0.9)), 'p99': r(at(0.99)), 'worst': r(s.isEmpty ? 0 : s.last)};
      }

      final build = frames.map((t) => ms(t.buildDuration)).toList();
      final raster = frames.map((t) => ms(t.rasterDuration)).toList();
      final slow = frames.where((t) => ms(t.buildDuration) > budget || ms(t.rasterDuration) > budget).length;
      return {'frames': frames.length, 'build_ms': stats(build), 'raster_ms': stats(raster), 'over_16.7ms': slow};
    }

    Future<void> phase(String name, Future<void> Function() body) async {
      await Future<void>.delayed(const Duration(milliseconds: 600)); // flush the previous phase's frames
      final start = timings.length;
      await body();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      phases[name] = timings.sublist(start);
      // Printed as each phase ends, so a later failure doesn't lose the figures.
      // ignore: avoid_print
      print('PERF $name: ${summarize(phases[name]!)}');
    }

    // Type through the test's own text input: no system keyboard or autofill on the phone.
    tester.testTextInput.register();
    await tester.pumpWidget(MallyApp(repositories: AppRepositories.demo()));
    await tester.pumpAndSettle();
    SchedulerBinding.instance.addTimingsCallback(collect);

    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'demo1234');
    await phase('sign_in_to_dashboard', () async {
      await tester.tap(find.byType(PrimaryButton));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget, reason: 'the dashboard should be showing after sign-in');

    final list = find.byType(Scrollable).first;
    await phase('scrolling', () async {
      for (var i = 0; i < 4; i++) {
        await tester.fling(list, const Offset(0, -900), 2600);
        await tester.pumpAndSettle();
        await tester.fling(list, const Offset(0, 900), 2600);
        await tester.pumpAndSettle();
      }
    });
    await phase('interactions', () async {
      await tester.tap(find.byTooltip('إخفاء المبالغ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('إظهار المبالغ'));
      await tester.pumpAndSettle();
      final card = find.text('إجمالي أرصدة المحافظ');
      await tester.fling(card, const Offset(-300, 0), 1500); // previous month (RTL)
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.fling(card, const Offset(300, 0), 1500); // back to this month
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    });
    await phase('transactions', () async {
      await tester.tap(find.text('العمليات'));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final txList = find.byType(CustomScrollView);
      for (var i = 0; i < 3; i++) {
        await tester.fling(txList, const Offset(0, -900), 2600);
        await tester.pumpAndSettle();
        await tester.fling(txList, const Offset(0, 900), 2600);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('مصروفات'));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TxRow).first);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('تفاصيل المصروف'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('الرئيسية'));
      await tester.pumpAndSettle();
    });
    SchedulerBinding.instance.removeTimingsCallback(collect);

    final report = {for (final e in phases.entries) e.key: summarize(e.value), 'all': summarize(timings)};
    binding.reportData = report;
    // ignore: avoid_print
    print('PERF all: ${report['all']}');
    expect(timings, isNotEmpty);
  });
}
