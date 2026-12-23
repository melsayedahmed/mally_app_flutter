import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart';
import 'parity_fakes.dart';

/// The pages that were on the website only, opened from «المزيد» on the real screens with
/// the local server's captured answers (test/fixtures/parity/x_*.json): what each shows and
/// what each form sends.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });
  setUp(() => FileActions.instance = FakeFiles());

  ParityTestRepos repos() {
    final f = ParityTestRepos();
    for (final e in {
      '/categories': 'x_categories',
      '/income-sources': 'x_income_sources',
      '/transaction-tags': 'x_tags',
      '/settings': 'x_settings',
      '/currencies': 'x_currencies',
      '/exchange-rates': 'x_rates',
      '/account/mcp': 'x_mcp',
      '/freelance/obligations': 'x_obligations',
      '/gold/report': 'x_gold_report',
      '/notifications/preferences': 'x_notification_prefs',
      '/investments/clouds': 'x_clouds',
      '/investments/corporate-actions': 'x_corporate_actions',
    }.entries) {
      f.api.route(e.key, e.value);
    }
    return f;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester, ParityTestRepos f, {bool english = false}) async {
    tester.view.physicalSize = const Size(390 * 3, 820 * 3);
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
    await tester.tap(find.text(english ? 'More' : 'المزيد'));
    await settle(tester);
  }

  Future<void> entry(WidgetTester tester, String label) async {
    for (var i = 0; i < 200 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).hitTestable().last);
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
  }

  testWidgets('settings pages from «المزيد» › «الإعدادات»: categories, tags, currencies and exchange rates, AI clients, privacy', (tester) async {
    final f = repos();
    await openMore(tester, f);
    await entry(tester, 'الإعدادات');

    await entry(tester, 'تصنيفاتك ومصادر دخلك');
    expect(find.text('التصنيفات'), findsWidgets);
    expect(find.text('أكل'), findsWidgets, reason: 'the server\'s categories are listed');
    await tester.tap(find.text('مصادر الدخل'));
    await settle(tester);
    expect(find.text('مرتب'), findsWidgets);
    await back(tester);

    await entry(tester, 'وسوم العمليات');
    expect(find.textContaining('وسوم ملوّنة شخصية'), findsOneWidget);
    await back(tester);

    await entry(tester, 'العملات وأسعار الصرف');
    // The language is the settings' own row, not a second time here.
    expect(find.text('لغة الواجهة'), findsNothing);
    expect(find.text('عملة الحساب'), findsOneWidget);
    expect(find.text('مقفلة'), findsOneWidget, reason: 'the development account has recorded amounts');
    expect(find.text('بتتحدّث تلقائياً مرتين في اليوم'), findsOneWidget);

    await entry(tester, 'أسعار الصرف');
    // The automatic rates (server 0143): one line per currency against the account's, nothing to type.
    expect(find.text('الأسعار التلقائية'), findsOneWidget);
    expect(find.text('1 USD = كم EGP'), findsOneWidget, reason: 'the account\'s pair, USD first');
    expect(find.text('إضافة سعر'), findsNothing);
    await back(tester);
    await back(tester);

    await entry(tester, 'عملاء الذكاء الاصطناعي (MCP)');
    expect(find.text('خادم MCP ميزة لمشتركي Pro.'), findsOneWidget);
    await back(tester);

    await entry(tester, 'سياسة الخصوصية');
    expect(find.text('باختصار'), findsOneWidget, reason: 'the bundled policy, first section');
  });

  testWidgets('a new category is sent as the API expects', (tester) async {
    final f = repos();
    await openMore(tester, f);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'تصنيفاتك ومصادر دخلك');
    await tester.tap(find.byTooltip('تصنيف جديد'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'كافيه');
    await tester.enterText(find.byType(TextField).at(1), '300');
    await tester.tap(find.text('نمط حياة'));
    await tester.pump();
    await tester.tap(find.text('إضافة التصنيف'));
    await settle(tester);
    final (method, _, body) = f.api.writes().single;
    expect(method, 'POST /categories');
    expect(body, {'name': 'كافيه', 'monthlyBudget': '300.00', 'kind': 'lifestyle', 'color': '#0f766e'});
  });

  testWidgets('a new tag is sent with its colour', (tester) async {
    final f = repos();
    await openMore(tester, f);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'وسوم العمليات');
    await tester.tap(find.byTooltip('وسم جديد'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'سفر');
    await tester.tap(find.text('حفظ'));
    await settle(tester);
    final (method, _, body) = f.api.writes().single;
    expect(method, 'POST /transaction-tags');
    expect(body, {'name': 'سفر', 'color': 'blue'});
  });

  testWidgets('investments pages: savings clouds, corporate actions, the gold report and intelligence settings (English)', (tester) async {
    await tester.runAsync(() => loadServerEnglish(rootBundle));
    final f = repos();
    await openMore(tester, f, english: true);
    // Investment intelligence and the corporate actions are inside «الاستثمارات».
    await entry(tester, 'Investments');
    await entry(tester, 'Investment Intelligence');
    await entry(tester, 'Intelligence Settings');
    expect(find.text('Price source and freshness'), findsOneWidget);
    expect(find.text('Indicators'), findsOneWidget);
    await back(tester);
    await back(tester);
    await entry(tester, 'Corporate actions');
    expect(find.text('Corporate actions'), findsWidgets);
    expect(find.textContaining('Record bonus shares'), findsOneWidget, reason: 'the page explanation, in English');
    await back(tester);
    await back(tester);
    await entry(tester, 'Gold & silver');
    await tester.tap(find.byTooltip('Gold report'));
    await settle(tester);
    expect(find.text('Overall performance'), findsOneWidget);
    await back(tester);
    await back(tester);
    await entry(tester, 'Savings clouds');
    expect(find.text('No clouds yet'), findsOneWidget);
  });
}
