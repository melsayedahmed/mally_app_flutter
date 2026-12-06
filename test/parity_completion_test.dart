import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/features/freelance/freelance_screens.dart';
import 'package:mally/features/invest_pro/strategy_lab_screens.dart';
import 'package:mally/features/invest_pro/subscriptions_screens.dart';
import 'package:mally/features/smart/life_events_screens.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart';
import 'parity_fakes.dart';

/// The parts finished after the first parity pass — IPO applications (payment,
/// allocation, refund…), rights, the Strategy Lab's rules and price imports,
/// life-event funding sources, freelance stage order — on the real screens
/// with the server's captured answers; what each form sends.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  setUp(() => FileActions.instance = FakeFiles());

  /// The web's English dictionary, loaded at launch by main() (a large asset: decoded off the test clock).
  Future<void> loadEnglish(WidgetTester tester) => tester.runAsync(() => loadServerEnglish(rootBundle));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  /// Signs in to the app shell, then opens [page] on top of it.
  Future<void> open(WidgetTester tester, ParityTestRepos f, Widget page, {double width = 390, bool english = false}) async {
    await loadEnglish(tester);
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MallyApp(repositories: f.repos));
    await tester.pumpAndSettle();
    if (english) {
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => page));
    await settle(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    for (var i = 0; i < 120 && f.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -120));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(of: find.widgetWithText(MallyTextField, label), matching: find.byType(TextField));

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
  }

  /// The captured application (cancelled after the real-API lifecycle), as it was while submitted and paid.
  Json submittedApplication() {
    final d = Map<String, dynamic>.from(parityFixture('application_detail') as Map);
    final a = Map<String, dynamic>.from(d['application'] as Map)
      ..['status'] = 'submitted'
      ..['allocationFinalOn'] = null
      ..['closedReason'] = null;
    d['application'] = a;
    d['state'] = 'paid';
    d['cash'] = [for (final c in (d['cash'] as List).cast<Map<String, dynamic>>()) if (c['role'] == 'payment' || c['role'] == 'funding') <String, dynamic>{...c, 'reversedAt': null, 'reversalReason': null}];
    d['allocations'] = const [];
    return d;
  }

  testWidgets('an application while paid (RTL, 360 dp): its status and figures, the next steps; a payment from a wallet is refused without the wallet and sent with it', (tester) async {
    final f = ParityTestRepos();
    final app = submittedApplication();
    f.api.routes['GET /investments/subscriptions/applications/5'] = (_, _) => app;
    await open(tester, f, const ApplicationScreen(id: 5), width: 360);
    expect(find.text('طلب الاكتتاب'), findsOneWidget);
    expect(find.text('الدفع'), findsOneWidget);
    for (final chip in ['تسجيل دفع', 'نتيجة تخصيص', 'النتيجة نهائية', 'رُفض الطلب', 'إلغاء الطلب']) {
      expect(find.widgetWithText(ActionChip, chip), findsOneWidget, reason: chip);
    }
    expect(find.widgetWithText(ActionChip, 'تسجيل استرداد'), findsNothing, reason: 'no refund before the result is final');
    await scrollTo(tester, find.text('التمويل المطلوب'));
    expect(find.text('التمويل المطلوب'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.widgetWithText(ActionChip, 'تسجيل دفع'), -200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.widgetWithText(ActionChip, 'تسجيل دفع'));
    await settle(tester);
    expect(find.text('تسجيل دفع الاكتتاب'), findsOneWidget);
    await tester.enterText(field('المبلغ المدفوع'), '250');
    await scrollTo(tester, find.text('من إحدى محافظك'));
    await tester.tap(find.text('من إحدى محافظك'));
    await settle(tester);
    await save(tester);
    expect(find.text('اختر المحفظة'), findsOneWidget);
    expect(f.api.writes(), isEmpty);
    await scrollTo(tester, find.byIcon(LucideIcons.wallet).first);
    await tester.tap(find.byIcon(LucideIcons.wallet).first);
    await settle(tester);
    await save(tester);
    final w = f.api.writes().single;
    expect(w.$1, 'POST /investments/subscriptions/applications/5/payments');
    final body = w.$3! as Map;
    expect(body['amount'], '250');
    expect(body['source'], 'wallet');
    expect(body['walletId'], isA<int>());
    expect(body['requestId'], isNotNull);
  });

  testWidgets('a cancelled application (the real captured one, English LTR): the reason, the money records; no payment actions', (tester) async {
    final f = ParityTestRepos();
    f.api.route('/investments/subscriptions/applications/5', 'application_detail');
    await open(tester, f, const ApplicationScreen(id: 5), english: true);
    expect(tester.widget<Directionality>(find.byType(Directionality).last).textDirection, TextDirection.ltr);
    expect(find.text('Subscription application'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Record a payment'), findsNothing);
    await scrollTo(tester, find.textContaining('Reason'));
    expect(find.textContaining('Reason'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('allocation result and the final result are sent as the API expects; rights sale too', (tester) async {
    final f = ParityTestRepos();
    final app = submittedApplication();
    await open(tester, f, AllocationResultScreen(d: app));
    await tester.enterText(field('الكمية المخصصة (سهم)'), '60.5');
    await tester.enterText(field('الرسوم الفعلية'), '2');
    await save(tester);
    var w = f.api.writes().last;
    expect(w.$1, 'POST /investments/subscriptions/applications/5/allocations');
    expect((w.$3! as Map)['quantity'], '60.5');
    expect((w.$3! as Map)['fees'], '2');
    expect((w.$3! as Map)['taxes'], '0');
    expect((w.$3! as Map)['unitPrice'], isNull, reason: 'empty: the application price');

    final rights = (parityFixture('rights') as List).cast<Map<String, dynamic>>();
    final v = rights.isNotEmpty
        ? rights.first
        : {
            'action': {'id': 9, 'assetName': 'سهم', 'rightsTradingEnd': null},
            'position': {'remaining': '50.0000'},
          };
    Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => SellRightsScreen(v: v)));
    await settle(tester);
    await tester.enterText(field('سعر بيع الحق'), '0.75');
    await save(tester);
    w = f.api.writes().last;
    expect(w.$1, 'POST /investments/rights/${(v['action'] as Map)['id']}/sell');
    expect((w.$3! as Map)['unitPrice'], '0.75');
    expect((w.$3! as Map)['quantity'], isNotEmpty);
  });

  testWidgets('a strategy: no way out is refused; with a stop loss its rules are sent (English)', (tester) async {
    final f = ParityTestRepos();
    await open(tester, f, const StrategyFormScreen(), english: true);
    expect(find.text('New strategy'), findsWidgets);
    await tester.enterText(field('Name'), 'RSI dip');
    await save(tester);
    expect(find.textContaining('exit'), findsWidgets);
    expect(f.api.writes(), isEmpty);
    await scrollTo(tester, field('Stop-loss % (optional)'));
    await tester.enterText(field('Stop-loss % (optional)'), '8');
    await save(tester);
    final w = f.api.writes().single;
    expect(w.$1, 'POST /strategy-lab/strategies');
    final def = (w.$3! as Map)['definition'] as Map;
    expect(def['version'], 1);
    expect((def['entry'] as List).single, {'kind': 'rsi_below', 'period': 14, 'value': 30});
    expect(def['exit'], isEmpty);
    expect(def['stopLossPercent'], 8);
  });

  testWidgets('a price file: picked, previewed by the server, a decision for its symbol, confirmed with the same bytes', (tester) async {
    final f = ParityTestRepos();
    final files = FileActions.instance as FakeFiles;
    files.nextPick = PickedFile(name: 'prices.csv', mimeType: 'text/csv', bytes: Uint8List.fromList('symbol,date,close\nABC,2024-01-01,10\n'.codeUnits));
    f.api.routes['POST /strategy-lab/imports/preview'] = (_, _) => {
          'ok': true,
          'fileName': 'prices.csv',
          'sameFile': null,
          'separator': ',',
          'columns': {'mapped': {'symbol': 'symbol', 'date': 'date', 'close': 'close'}, 'ignored': [], 'refused': []},
          'dateFormat': 'iso',
          'totalRows': 1,
          'accepted': 1,
          'duplicates': 0,
          'rejectedTotal': 0,
          'rejected': [],
          'instruments': [
            {'symbol': 'ABC', 'rows': 1, 'identity': {'kind': 'declare', 'isin': null, 'name': null}, 'coverage': {'firstDate': '2024-01-01', 'lastDate': '2024-01-01', 'missingTradingDays': 0, 'longestGap': 0}, 'diff': null, 'basisConflict': false, 'outsidePeriod': 0},
          ],
          'modeRequired': false,
          'canConfirm': true,
        };
    f.api.routes['POST /strategy-lab/imports'] = (_, _) => {'bars': 1, 'skipped': 0, 'rejected': 0};
    // The development account has no price source yet: one as the server lists it.
    final sources = [
      {'id': 3, 'name': 'نشرة البورصة', 'kind': 'exchange', 'url': null, 'notes': null, 'archivedAt': null, 'createdAt': '2026-12-06T10:00:00.000Z', 'imports': 0, 'experiments': 0},
    ];
    f.api.routes['GET /strategy-lab/sources'] = (_, _) => sources;
    await open(tester, f, const PriceImportScreen());
    await tester.tap(find.text('ملف CSV'));
    await settle(tester);
    await tester.tap(find.text(sources.first['name'] as String));
    await tester.tap(find.text('كما تداولت (غير معدلة)'));
    await settle(tester);
    await scrollTo(tester, find.text('معاينة (لا يُحفظ شيء)'));
    await tester.tap(find.text('معاينة (لا يُحفظ شيء)'));
    await settle(tester);
    expect(f.api.calls.where((c) => c.$1 == 'POST /strategy-lab/imports/preview').single.$2!['sourceId'], sources.first['id']);
    await scrollTo(tester, find.text('تعريف سهم تاريخي'));
    await tester.tap(find.text('تعريف سهم تاريخي'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'اسم الشركة'), 'شركة أ ب ج');
    await scrollTo(tester, find.text('تأكيد الاستيراد'));
    await tester.tap(find.text('تأكيد الاستيراد'));
    await settle(tester);
    final w = f.api.writes().where((c) => c.$1 == 'POST /strategy-lab/imports').single.$3! as Map;
    expect(w['content'], isNotEmpty);
    expect(w['decisions'], [
      {'symbol': 'ABC', 'action': 'declare', 'name': 'شركة أ ب ج', 'isin': null, 'listedOn': null, 'delistedOn': null},
    ]);
    expect(w['requestId'], isNotNull);
  });

  testWidgets('a life-event plan: a funding source in dollars needs its rate; the plan is sent with it', (tester) async {
    final f = ParityTestRepos();
    final event = parityFixture('life_event') as Map<String, dynamic>;
    await open(tester, f, LifePlanFormScreen(event: event.containsKey('event') ? event['event'] as Json : event));
    await tester.enterText(field('اسم الخطة'), 'خطة بمصادر');
    await scrollTo(tester, find.text('إضافة مصدر'));
    await tester.tap(find.text('إضافة مصدر'));
    await settle(tester);
    await tester.enterText(field('المبلغ كل شهر'), '1500');
    await tester.enterText(field('العملة'), 'USD');
    await tester.pump();
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    expect(find.text('أدخل سعر الصرف: كم يساوي 1 من عملة المصدر بعملة المناسبة'), findsOneWidget);
    await tester.enterText(find.descendant(of: find.widgetWithText(MallyTextField, 'سعر الصرف: 1 USD = ? EGP'), matching: find.byType(TextField)), '48.25');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    expect(find.textContaining('1500 USD'), findsOneWidget);
    await save(tester);
    final w = f.api.writes().single;
    expect(w.$1, startsWith('POST /life-events/'));
    final sources = (w.$3! as Map)['sources'] as List;
    expect(sources.single, {'kind': 'monthly_income', 'label': null, 'amount': '1500', 'currency': 'USD', 'rate': '48.25', 'frequency': 'monthly', 'startDate': isA<String>(), 'months': null});
  });

  testWidgets('freelance: a stage moved down sends the new order', (tester) async {
    final f = ParityTestRepos();
    await open(tester, f, ProjectScreen(id: f.projectId));
    await scrollTo(tester, find.byTooltip('تحريك لأسفل').first);
    await tester.tap(find.byTooltip('تحريك لأسفل').first);
    await settle(tester);
    final w = f.api.writes().single;
    expect(w.$1, 'PUT /freelance/projects/${f.projectId}/stages/order');
    expect((w.$3! as Map)['stageIds'], [6, 5]);
  });
}
