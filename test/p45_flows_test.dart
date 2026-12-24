import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/recurring/recurring_screens.dart';
import 'package:mally/features/wealth/liquidity_screen.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart' show FakeCalendar, iso;
import 'p45_fakes.dart';

/// P4 (wealth & investments) and P5 (financial intelligence) on the phone:
/// opened from «المزيد», in Arabic and English, dark and light, at narrow
/// widths; loading, error (and retry), empty and success; what each form
/// sends, and that a suggestion never records anything by itself.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester, AppRepositories repos, {double width = 390, Brightness phone = Brightness.dark, bool english = false}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(MallyApp(repositories: repos));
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
    for (var i = 0; i < 120 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    // A section may carry the same title as its entry (it comes first): the entry is the last one.
    await tester.tap(find.text(label).hitTestable().last);
    await settle(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    if (f.hitTestable().evaluate().isNotEmpty) return;
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    await tester.scrollUntilVisible(f, 250, scrollable: page);
    await tester.pumpAndSettle();
  }

  testWidgets('net worth at 320 dp (dark): today\'s figures, parts that add up, history, a part opens its page', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 320);
    await entry(tester, 'صافي الثروة');
    expect(find.text('إجمالي الأصول'), findsWidgets);
    expect(find.text('السيولة المتاحة'), findsOneWidget);
    await scrollTo(tester, find.text('مكونات الثروة'));
    await scrollTo(tester, find.text('الذهب'));
    await tester.tap(find.text('الذهب'));
    await settle(tester);
    expect(find.text('الذهب والفضة'), findsWidgets);
    expect(f.script.calls, contains('gold:gold'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('net liquidity (dark, 320 dp): wallets + money coming − what falls due in the period = the result; a ticked box adds its line, assets with their installments', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 320);
    // Inside «صافي الثروة».
    await entry(tester, 'صافي الثروة');
    await entry(tester, 'صافي السيولة');
    expect(find.text('الناتج'), findsWidgets);
    expect(find.text('سداد الكروت في الفترة'), findsOneWidget);
    expect(find.text('الديون والأقساط في الفترة'), findsOneWidget);
    expect(find.text('أقساط الأصول المتبقية'), findsNothing);
    await scrollTo(tester, find.text('الدهب'));
    // Nothing ticked: each extra is only a box (one text), not a line of the calculation yet.
    expect(find.text('الدهب'), findsOneWidget);
    await tester.tap(find.text('الدهب'));
    await settle(tester);
    expect(LiquidityScreen.extras.value, {'gold'});
    await scrollTo(tester, find.text('الأصول والممتلكات'));
    await tester.tap(find.text('الأصول والممتلكات'));
    await settle(tester);
    // The calculation is at the top: back up to see the assets' line and their installments under it.
    await tester.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last, const Offset(0, 3000));
    await settle(tester);
    expect(find.text('أقساط الأصول المتبقية'), findsOneWidget);
    // The ticked ones are lines of the calculation now.
    expect(find.text('الدهب'), findsWidgets);
    expect(find.text('الأصول والممتلكات'), findsWidgets);
    expect(LiquidityScreen.extras.value, {'gold', 'assets'});
    // The money coming this month: the calendar's salary today (unnamed: its kind), a line of the calculation and its
    // own box, ticked.
    final calendar = f.repos.calendar as FakeCalendar;
    final now = DateTime.now();
    expect(calendar.ranges.last.$1, DateTime(now.year, now.month, 1));
    expect(calendar.ranges.last.$2, DateTime(now.year, now.month + 1, 0));
    expect(find.text('فلوس جاية لك'), findsWidgets);
    await scrollTo(tester, find.text('المرتب'));
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'المرتب')).value, isTrue);
    await tester.tap(find.text('المرتب'));
    await settle(tester);
    expect(LiquidityScreen.skipped.value, {'salary:1:${iso(DateTime(now.year, now.month, now.day))}'});
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'المرتب')).value, isFalse);
    // What is owed in the period: the demo's debt to «خالي محمود» has no due date — listed and counted, it can be unticked.
    expect(find.text('فلوس عليك في الفترة'), findsOneWidget);
    await scrollTo(tester, find.text('خالي محمود'));
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'خالي محمود')).value, isTrue);
    await tester.tap(find.text('خالي محمود'));
    await settle(tester);
    expect(LiquidityScreen.skipped.value.where((k) => k.startsWith('debt:')), hasLength(1));
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'خالي محمود')).value, isFalse);
    // The period's choice is at the top of the page.
    await tester.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last, const Offset(0, 3000));
    await settle(tester);
    // Two months: the calendar is read again up to the end of next month.
    await tester.tap(find.text('شهرين'));
    await settle(tester);
    expect(calendar.ranges.last.$2, DateTime(now.year, now.month + 2, 0));
    // Two months: the lowest day and month by month; what goes out — the calendar's internet bill today and the
    // daily spending (the forecast's 53.58 a day), each with its box, ticked.
    expect(find.textContaining('أوطى رصيد في الفترة'), findsOneWidget);
    expect(find.text('شهر بشهر'), findsOneWidget);
    await scrollTo(tester, find.widgetWithText(CheckboxListTile, 'اشتراك نت'));
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'اشتراك نت')).value, isTrue);
    await scrollTo(tester, find.widgetWithText(CheckboxListTile, 'مصروفك اليومي المتوقع'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'مصروفك اليومي المتوقع'));
    await settle(tester);
    expect(LiquidityScreen.skipped.value, contains(liquidityDailyKey));
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'مصروفك اليومي المتوقع')).value, isFalse);
    // Back to the default for the other tests (the choices last while the app is open).
    LiquidityScreen.extras.value = const {};
    LiquidityScreen.skipped.value = const {};
    LiquidityScreen.months.value = 1;
    await settle(tester);
    expect(find.text('أقساط الأصول المتبقية'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('«التقارير» has four tabs: the fourth is «صافي السيولة» with its period (light, 320 dp)', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 320, phone: Brightness.light);
    await entry(tester, 'التقارير');
    for (final tab in ['شهري', 'سنوي', 'مالي دقيق', 'السيولة']) {
      expect(find.text(tab), findsOneWidget);
    }
    await tester.tap(find.text('السيولة'));
    await settle(tester);
    expect(find.text('الحسبة'), findsOneWidget);
    expect(find.text('الشهر الحالي'), findsOneWidget);
    expect(find.text('سداد الكروت في الفترة'), findsOneWidget);
    final calendar = f.repos.calendar as FakeCalendar;
    final now = DateTime.now();
    expect(calendar.ranges.last.$2, DateTime(now.year, now.month + 1, 0));
    await tester.tap(find.text('3 شهور'));
    await settle(tester);
    expect(calendar.ranges.last.$2, DateTime(now.year, now.month + 3, 0));
    LiquidityScreen.months.value = 1;
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failure says why and retries; the demo build never invents figures', (tester) async {
    final f = P45Repos();
    f.script.fail['netWorth'] = const WriteFailure(message: 'تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.');
    await openMore(tester, f.repos);
    await entry(tester, 'صافي الثروة');
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
    f.script.fail.clear();
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.text('إجمالي الأصول'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    final demo = AppRepositories.demo();
    await openMore(tester, demo);
    await entry(tester, 'الاستثمارات');
    expect(find.text('هذه الشاشة تحتاج الاتصال بالخادم'), findsOneWidget);
  });

  testWidgets('investments (EN, light): the portfolio, a holding\'s chart, and a buy that sends exactly what was typed', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, english: true, phone: Brightness.light);
    await entry(tester, 'Investments');
    expect(find.text('Current value'), findsOneWidget);
    await scrollTo(tester, find.text('محفظة ثاندر'));
    await tester.tap(find.text('محفظة ثاندر'));
    await settle(tester);
    expect(find.text('Holdings'), findsOneWidget);
    await scrollTo(tester, find.textContaining('COMI'));
    await tester.tap(find.textContaining('COMI').first);
    await settle(tester);
    expect(find.text('Price over time'), findsOneWidget);
    await tester.tap(find.text('Purchase').first);
    await settle(tester);
    await tester.tap(find.widgetWithText(PrimaryButton, 'Record the purchase'));
    await tester.pump();
    expect(f.investments.writes, isEmpty, reason: 'nothing typed: nothing sent');
    await tester.enterText(find.byType(TextField).at(0), '10');
    await tester.enterText(find.byType(TextField).at(1), '95.50');
    await tester.pump();
    await scrollTo(tester, find.textContaining('taken from the portfolio'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'Record the purchase'));
    await settle(tester);
    final (_, body) = f.investments.writes.single;
    expect(body, containsPair('type', 'buy'));
    expect(body, containsPair('quantity', '10'));
    expect(body, containsPair('unitPrice', '95.50'));
    expect(body, containsPair('assetId', 133));
  });

  testWidgets('the market today: indices and every stock — was, now and the change; falling ones, and a search', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الاستثمارات');
    await entry(tester, 'السوق اليوم');
    expect(find.text('EGX 30'), findsOneWidget);
    expect(find.textContaining('المصدر: TradingView'), findsOneWidget);
    await scrollTo(tester, find.textContaining('COMI ·'));
    expect(find.textContaining('TMGH ·'), findsOneWidget);
    expect(find.textContaining('في محافظك'), findsOneWidget);
    await tester.tap(find.text('نازلة'));
    await settle(tester);
    expect(find.textContaining('TMGH ·'), findsOneWidget);
    expect(find.textContaining('COMI ·'), findsNothing);
    await tester.tap(find.text('الكل'));
    await tester.enterText(find.byType(TextField).first, 'الشرقية');
    await settle(tester);
    expect(find.textContaining('EAST ·'), findsOneWidget);
    expect(find.textContaining('TMGH ·'), findsNothing);
    expect(f.investments.writes, isEmpty, reason: 'a page to read: nothing is sent');
  });

  testWidgets('adding a stock: picked from the list of EGX stocks, its industry suggested as the sector; the list\'s id is sent', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الاستثمارات');
    await scrollTo(tester, find.text('محفظة ثاندر'));
    await tester.tap(find.text('محفظة ثاندر'));
    await settle(tester);
    // «سهم» is the last of the quick actions (a row that scrolls sideways).
    final row = find.byWidgetPredicate((w) => w is Scrollable && (w.axisDirection == AxisDirection.left || w.axisDirection == AxisDirection.right)).first;
    await tester.scrollUntilVisible(find.text('سهم'), 80, scrollable: row);
    await tester.tap(find.text('سهم').first);
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'اتص');
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    await tester.tap(find.text('المصرية للاتصالات').first);
    await settle(tester);
    expect(find.textContaining('سهم من القائمة: ETEL'), findsOneWidget);
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة'));
    await settle(tester);
    final (what, body) = f.investments.writes.last;
    expect(what, 'addStock');
    expect(body, containsPair('securityId', 7));
    expect(body, containsPair('name', 'المصرية للاتصالات'));
    expect(body, containsPair('sector', 'الاتصالات'));
    expect((body as Map).containsKey('symbol'), isFalse);
  });

  testWidgets('gold: purity, a weight with at most 3 decimals, the amount — no wallet means no wallet movement', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 360);
    await entry(tester, 'الذهب والفضة');
    expect(find.text('متوسط تكلفة الجرام'), findsOneWidget);
    await tester.tap(find.byTooltip('شراء'));
    await settle(tester);
    await tester.tap(find.text('21'));
    await tester.enterText(find.byType(TextField).at(0), '2.5555');
    await tester.enterText(find.byType(TextField).at(1), '10500');
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة'));
    await tester.pump();
    expect(find.text('الوزن بالجرام (حتى 3 منازل عشرية)'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '2.5');
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة'));
    await settle(tester);
    final (what, body) = f.wealth.writes.single;
    expect(what, 'buyGold');
    expect(body, allOf(containsPair('karat', 21), containsPair('weightGrams', '2.5'), containsPair('purchasePrice', '10500'), containsPair('walletId', null)));
  });

  testWidgets('gold calculator per karat: 24K rows as before; 21K starts empty and a row is added with its karat; a row is edited', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 360);
    await entry(tester, 'الذهب والفضة');
    await tester.tap(find.byTooltip('حاسبة الذهب'));
    await settle(tester);
    expect(find.text('الأوزان — عيار 24'), findsOneWidget);
    await tester.tap(find.text('عيار 21'));
    await settle(tester);
    expect(find.text('لا توجد صفوف لعيار 21'), findsOneWidget);
    await tester.tap(find.byTooltip('إضافة صف'));
    await settle(tester);
    expect(find.text('إضافة صف — عيار 21'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '5');
    await tester.enterText(find.byType(TextField).at(1), '300');
    await tester.enterText(find.byType(TextField).at(2), '0');
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة'));
    await settle(tester);
    final (what, body) = f.wealth.writes.single;
    expect(what, 'addCalculatorRow');
    expect(body, {'weightGrams': '5', 'commissionPerGram': '300', 'cashbackPerGram': '0', 'karat': 21});
    // Back on 24K: a row opens its form, which keeps its karat (none sent).
    await tester.tap(find.textContaining('عيار 24 (9)').hitTestable().first);
    await settle(tester);
    await tester.tap(find.text('1 جم').first);
    await settle(tester);
    expect(find.text('تعديل صف — عيار 24'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '180');
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    final (what2, edited) = f.wealth.writes.last;
    expect(what2, 'updateCalculatorRow');
    expect(edited, allOf(containsPair('commissionPerGram', '180'), isNot(contains('karat'))));
  });

  testWidgets('gold: a purchase and a sale edited — filled in, a piece partly sold keeps its karat', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 360);
    await entry(tester, 'الذهب والفضة');
    await tester.tap(find.byTooltip('إجراءات').first);
    await settle(tester);
    await tester.tap(find.text('تعديل').last);
    await settle(tester);
    expect(find.text('تعديل الشراء'), findsOneWidget);
    expect(find.textContaining('من هذه القطعة: عيارها ثابت'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '9000');
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    final (what, body) = f.wealth.writes.single;
    expect(what, 'updateGold');
    expect(body, allOf(containsPair('id', 133), containsPair('purchasePrice', '9000'), isNot(contains('metal'))));
    await scrollTo(tester, find.byTooltip('إجراءات البيع'));
    await tester.tap(find.byTooltip('إجراءات البيع'));
    await settle(tester);
    await tester.tap(find.text('تعديل البيع'));
    await settle(tester);
    expect(find.text('تعديل البيع'), findsWidgets);
    await tester.enterText(find.byType(TextField).at(2), '15');
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    final (what2, sale) = f.wealth.writes.last;
    expect(what2, 'updateGoldSale');
    expect(sale, allOf(containsPair('id', 135), containsPair('saleFees', '15'), isNot(contains('sourcePurchaseId'))));
  });

  testWidgets('certificates: the schedule, and an overdue return recorded as received', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الشهادات والودائع');
    await scrollTo(tester, find.textContaining('BM-2026-001').last);
    await tester.tap(find.textContaining('BM-2026-001').last);
    await settle(tester);
    expect(find.text('جدول العوائد'), findsOneWidget);
    // «استلام» only on the returns already due (the fixture's 1 Nov and 1 Dec 2026), never on a later one.
    expect(find.widgetWithText(FilledButton, 'استلام'), findsNWidgets(2));
    await scrollTo(tester, find.widgetWithText(FilledButton, 'استلام').first);
    await tester.tap(find.widgetWithText(FilledButton, 'استلام').first);
    await settle(tester);
    await tester.tap(find.text('بدون محفظة'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'متابعة'));
    await settle(tester);
    expect(f.wealth.writes, isEmpty, reason: 'a summary to confirm first');
    expect(find.textContaining('لن يُضاف أي مبلغ'), findsOneWidget);
    await tester.tap(find.widgetWithText(PrimaryButton, 'تأكيد الاستلام'));
    await settle(tester);
    final (what, body) = f.wealth.writes.single;
    expect(what, 'receiveReturn');
    expect(body, allOf(containsPair('receiptMethod', 'no_wallet'), isNot(contains('walletId'))));
  });

  testWidgets('certificates: a return received from «العوائد القادمة», into a wallet that must be chosen', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الشهادات والودائع');
    await tester.tap(find.widgetWithText(FilledButton, 'استلام').first);
    await settle(tester);
    expect(find.text('استلام العائد 2'), findsOneWidget);
    await tester.tap(find.widgetWithText(PrimaryButton, 'متابعة'));
    await settle(tester);
    expect(find.text('اختر المحفظة التي استلمت فيها العائد'), findsOneWidget);
    expect(f.wealth.writes, isEmpty);
  });

  testWidgets('assets: value, gain, the payment plan with its overdue lines, and a payment from outside the wallets', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الأصول والممتلكات');
    expect(find.text('أقساط الأصول المتبقية'), findsOneWidget);
    await tester.tap(find.text('شقة التجمع'));
    await settle(tester);
    await scrollTo(tester, find.text('خطة الدفع'));
    expect(find.text('متأخر'), findsWidgets);
    await tester.tap(find.text('دفع'));
    await settle(tester);
    await tester.tap(find.text('من خارج المحافظ'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'تسجيل الدفعة'));
    await settle(tester);
    final (what, body) = f.wealth.writes.single;
    expect(what, 'payAsset');
    expect(body, allOf(containsPair('method', 'external'), containsPair('walletId', null), containsPair('amount', '50000.00')));
  });

  testWidgets('zakat: what you confirm reloads the estimate; the disclaimer is always there', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 340);
    await entry(tester, 'الزكاة');
    expect(find.text('الزكاة التقديرية المستحقة'), findsOneWidget);
    await scrollTo(tester, find.text('بقي مالي فوق النصاب طوال الحول'));
    await tester.tap(find.text('بقي مالي فوق النصاب طوال الحول'));
    await settle(tester);
    expect(f.script.calls, contains('zakatPreview:nisabMaintained'));
    await scrollTo(tester, find.textContaining('وليست فتوى'));
  });

  testWidgets('zakat: a checkbox for every wallet and holding; ticking saves the choice, nothing else', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 340);
    await entry(tester, 'الزكاة');
    await scrollTo(tester, find.text('اختار اللي يدخل في الزكاة'));
    expect(find.text('الكاش والحسابات والمحافظ'), findsOneWidget);
    // Leave one wallet out.
    await scrollTo(tester, find.text('الكاش'));
    await tester.tap(find.text('الكاش'));
    await settle(tester);
    expect(f.wealth.writes.last.$1, 'setZakatChoices');
    expect(f.wealth.writes.last.$2, {'extra': {'parts': ['wallets'], 'excludedWallets': [2], 'assetCategories': <String>[]}});
    // Choose the stocks too, and the debts to be deducted.
    await scrollTo(tester, find.text('الأسهم والصناديق'));
    await tester.tap(find.text('الأسهم والصناديق'));
    await settle(tester);
    expect(f.wealth.writes.last.$2, {'extra': {'parts': ['wallets', 'stocks'], 'excludedWallets': <int>[], 'assetCategories': <String>[]}});
    await scrollTo(tester, find.text('ديون عليك'));
    await tester.tap(find.text('ديون عليك'));
    await settle(tester);
    expect((f.wealth.writes.last.$2 as Map)['extra']['parts'], ['wallets', 'debts']);
    // The gold is its own checkbox (a settings flag).
    await scrollTo(tester, find.text('الذهب الاستثماري'));
    await tester.tap(find.text('الذهب الاستثماري'));
    await settle(tester);
    expect(f.wealth.writes.last.$2, {'includeGold': false});
    expect(f.wealth.writes.map((w) => w.$1).toSet(), {'setZakatChoices'});
    await scrollTo(tester, find.text('الأموال الأخرى المختارة'));
  });

  testWidgets('intelligence (EN): the month with what changed and why; the week on demand', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, english: true);
    await entry(tester, 'Analysis');
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.textContaining('Largest expense'), findsOneWidget);
    await tester.tap(find.text('This week'));
    await settle(tester);
    expect(f.script.calls, contains('summary:week'));
  });

  testWidgets('forecast: 7 / 30 / 90 days, the assumptions and how confidence is worked out', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    // «التحليل», its forecast tab.
    await entry(tester, 'التحليل');
    await tester.tap(find.text('التوقع'));
    await settle(tester);
    expect(find.text('موثوقية التوقع'), findsOneWidget);
    await tester.tap(find.text('90 يوماً'));
    await settle(tester);
    await scrollTo(tester, find.text('الافتراضات'));
    await scrollTo(tester, find.textContaining('الإنفاق غير المجدول:'));
    await scrollTo(tester, find.text('كيف تُحسب الموثوقية'));
    expect(find.text('طول السجل'), findsOneWidget);
    expect(f.script.calls.where((c) => c == 'forecast').length, 1, reason: 'one load for all horizons');
  });

  testWidgets('health: no invented score without data; each factor says what is missing and its rule', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, english: true, phone: Brightness.light);
    await entry(tester, 'Analysis');
    await tester.tap(find.text('Financial health'));
    await settle(tester);
    expect(find.text('Not enough data'), findsOneWidget);
    await scrollTo(tester, find.text('Savings rate'));
    expect(find.textContaining('Not counted'), findsWidgets);
    expect(find.textContaining('(Income − expenses) ÷ income'), findsOneWidget);
  });

  testWidgets('alerts: dismissed one disappears; thresholds are validated and sent', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    // «الإعدادات» → «الإشعارات».
    await entry(tester, 'الإعدادات');
    await entry(tester, 'التنبيهات الذكية');
    final before = f.insights.dismissed.length;
    await tester.tap(find.byTooltip('إخفاء').first);
    await settle(tester);
    expect(f.insights.dismissed.length, before + 1);
    await tester.tap(find.text('تخصيص التنبيهات'));
    await settle(tester);
    final threshold = find.widgetWithText(TextField, '1000.00');
    await tester.enterText(threshold, '');
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await tester.pump();
    expect(f.insights.savedSettings, isNull, reason: 'turned on, an empty limit is refused (no limit of ours)');
    expect(find.text('اكتب الحد اللي تحب يوصلك تنبيه لما الرصيد يقل عنه'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2500');
    await tester.tap(find.text('50%'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    expect(f.insights.savedSettings, allOf(containsPair('lowBalanceThreshold', '2500'), containsPair('spendingChangePercent', 50)));
  });

  testWidgets('a repeating expense opens the recurring form filled in — nothing is recorded until you save', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'التحليل');
    await scrollTo(tester, find.text('اقتراحات التكرار'));
    await tester.tap(find.text('اقتراحات التكرار'));
    await settle(tester);
    expect(find.text('باقة النت 140 جيجا'), findsOneWidget);
    await tester.tap(find.text('سجّلها كمعاملة متكررة'));
    await settle(tester);
    expect(find.byType(RecurringFormScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'باقة النت 140 جيجا'), findsOneWidget);
    expect(find.widgetWithText(TextField, '450.00'), findsOneWidget);
    expect(f.script.calls.where((c) => c.contains('create')), isEmpty);
  });

  testWidgets('unusual transactions: the reason with its figures; "normal" hides it', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos, width: 360);
    await entry(tester, 'التحليل');
    await scrollTo(tester, find.text('العمليات غير المعتادة'));
    await tester.tap(find.text('العمليات غير المعتادة'));
    await settle(tester);
    expect(find.textContaining('8.3 أضعاف المعتاد'), findsOneWidget);
    expect(find.textContaining('هل سُجل مرتين'), findsOneWidget);
    await tester.tap(find.text('طبيعي — تجاهل').first);
    await settle(tester);
    expect(f.insights.dismissed, ['unusual:901']);
    expect(find.textContaining('8.3 أضعاف المعتاد'), findsNothing);
  });

  testWidgets('goals: progress from the server; a portfolio-value goal needs its portfolio', (tester) async {
    final f = P45Repos();
    await openMore(tester, f.repos);
    await entry(tester, 'الأهداف الاستثمارية');
    expect(find.text('مليون في المحفظة'), findsOneWidget);
    expect(find.text('5.17%'), findsOneWidget);
    await tester.tap(find.byTooltip('هدف جديد'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'هدف');
    await tester.enterText(find.byType(TextField).at(1), '50000');
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة'));
    await tester.pump();
    expect(find.text('اختر المحفظة التي يقاس بها الهدف'), findsOneWidget);
    expect(f.investments.writes, isEmpty);
  });
}
