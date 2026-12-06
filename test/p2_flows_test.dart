import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/features/cards/card_face.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/features/associations/association_detail_screen.dart';
import 'package:mally/features/cards/card_detail_screen.dart';
import 'package:mally/features/installments/plan_detail_screen.dart';
import 'package:mally/features/recurring/recurring_screens.dart';
import 'package:mally/features/settlements/settlement_detail_screen.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// P2 — loans & debts, credit cards, installment plans, associations,
/// recurring transactions — on the demo data, from «المزيد»: each list, a
/// record's details, and a form's validation, at phone widths, AR/EN, dark/light.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester, {double width = 390, Brightness phone = Brightness.dark, bool english = false}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(MallyApp(repositories: demoRepos()));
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
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text(label));
    await settle(tester);
  }

  for (final width in [320.0, 430.0]) {
    testWidgets('loans & debts at ${width.toInt()} dp: totals, a loan, a repayment form, the debts tab', (tester) async {
      await openMore(tester, width: width);
      await entry(tester, 'السلف والديون');
      expect(find.text('سلف لم تُرد بعد'), findsOneWidget);
      await tester.tap(find.text('أحمد'));
      await settle(tester);
      expect(find.byType(SettlementDetailScreen), findsOneWidget);
      await tester.tap(find.text('تسجيل استرداد'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '99999');
      await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('المبلغ أكبر من المتبقي'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '100');
      await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
      await settle(tester);
      expect(find.text('تم تسجيل الاسترداد'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.text('ديون عليّ'));
      await settle(tester);
      expect(find.text('ديون عليك لم تُسدد'), findsOneWidget);
    });
  }

  testWidgets('credit cards (EN, light, 360 dp): the card, its purchases and payments', (tester) async {
    await openMore(tester, width: 360, phone: Brightness.light, english: true);
    await entry(tester, 'Credit cards');
    expect(find.text('Owed on cards'), findsOneWidget);
    await tester.ensureVisible(find.byType(CardFace));
    await tester.tap(find.byType(CardFace));
    await settle(tester);
    expect(find.byType(CardDetailScreen), findsOneWidget);
    await tester.tap(find.text('Purchases'));
    await settle(tester);
    expect(find.text('موبايل'), findsOneWidget);
    await tester.tap(find.text('Payments'));
    await settle(tester);
  });

  testWidgets('installment plans: the plan, paying the next installment', (tester) async {
    await openMore(tester);
    await entry(tester, 'خطط التقسيط');
    await tester.tap(find.text('ثلاجة').first);
    await settle(tester);
    expect(find.byType(PlanDetailScreen), findsOneWidget);
    expect(find.text('2 من 6 أقساط'), findsWidgets);
    await tester.tap(find.text('دفع القسط القادم'));
    await settle(tester);
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    expect(find.text('تم سداد القسط'), findsOneWidget);
    expect(find.text('3 من 6 أقساط'), findsWidgets);
  });

  testWidgets('associations: half a share shows a half turn; the form adds a turn per share', (tester) async {
    await openMore(tester, width: 360);
    await entry(tester, 'الجمعيات');
    await tester.tap(find.text('جمعية العيلة'));
    await settle(tester);
    expect(find.byType(AssociationDetailScreen), findsOneWidget);
    expect(find.text('الحصة الثانية (نصف حصة)'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.byTooltip('إضافة جمعية'));
    await settle(tester);
    await tester.ensureVisible(find.text('2.5'));
    await tester.tap(find.text('2.5'));
    await tester.pumpAndSettle();
    expect(find.text('دور حصة كاملة'), findsNWidgets(2));
    expect(find.text('دور نص فرد (نصف القبض)'), findsOneWidget);
  });

  testWidgets('recurring transactions: the list, a schedule waiting for confirmation, the form\'s labels', (tester) async {
    await openMore(tester, width: 320);
    await entry(tester, 'المعاملات المتكررة');
    expect(find.text('1 بانتظار التأكيد'), findsOneWidget);
    await tester.tap(find.text('تحويل للادخار'));
    await settle(tester);
    expect(find.byType(RecurringDetailScreen), findsOneWidget);
    expect(find.text('سجّل'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.byTooltip('إضافة معاملة متكررة'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(2), '3');
    await tester.pump();
    expect(find.text('كل 3 أشهر'), findsOneWidget);
  });
}
