import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/features/wallets/wallet_card.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/data/transactions/transactions_repository.dart';
import 'package:mally/features/transactions/widgets/tx_row.dart';
import 'package:mally/ui/shell/bottom_nav.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Quick add, the transaction forms (validation, one save per tap, edit,
/// delete, transfers) and «المحافظ» — on the demo data, at phone widths,
/// both languages, both themes.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  Future<AppRepositories> pumpSignedIn(WidgetTester tester, {double width = 390, Brightness phone = Brightness.dark, bool english = false}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final repos = demoRepos();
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
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    return repos;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openTransactions(WidgetTester tester) async {
    await tester.tap(find.text('المزيد'));
    await settle(tester);
    await tester.tap(find.text('العمليات'));
    await settle(tester);
  }

  Future<void> openQuickAdd(WidgetTester tester, String kind) async {
    await tester.tap(find.byType(MallyAddButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(kind).last);
    await settle(tester);
  }

  for (final width in [320.0, 390.0, 430.0]) {
    testWidgets('quick add an expense at ${width.toInt()} dp: validation, one save, it shows in the list', (tester) async {
      final repos = await pumpSignedIn(tester, width: width);
      await openQuickAdd(tester, 'مصروف');
      expect(find.text('إضافة مصروف'), findsOneWidget);

      // Nothing filled: the server's rules, on the form.
      await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب'), findsOneWidget);
      expect(find.text('اختر التصنيف'), findsOneWidget);
      expect(find.text('اختر المحفظة'), findsOneWidget, reason: 'no wallet is chosen for the user');

      await tester.enterText(find.byType(TextField).first, '123.45');
      await tester.tap(find.text('مطاعم'));
      await tester.ensureVisible(find.text('كاش'));
      await tester.tap(find.text('كاش'));
      // The description sits below «الشراء كان بعملة تانية» once a wallet is chosen: scrolled to, as a finger would.
      await tester.ensureVisible(find.byType(TextField).at(1));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'اختبار النموذج');
      await tester.pumpAndSettle();

      // Two quick taps: one record.
      final before = (repos.transactions as DemoTransactionsRepository).month(DateTime.now().year, DateTime.now().month).records.length;
      final save = find.widgetWithText(PrimaryButton, 'حفظ');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.tap(save, warnIfMissed: false);
      await settle(tester);
      final after = (repos.transactions as DemoTransactionsRepository).month(DateTime.now().year, DateTime.now().month).records.length;
      expect(after, before + 1);
      expect(find.text('تم تسجيل المصروف'), findsOneWidget);

      // «العمليات» (first in «المزيد») lists it.
      await openTransactions(tester);
      // The list builds lazily and sorts by time: the new row may be below others of the same day.
      for (var i = 0; i < 12 && find.textContaining('اختبار النموذج').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(CustomScrollView).hitTestable().first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('اختبار النموذج'), findsWidgets);
    });
  }

  testWidgets('an expense: edit the amount, then delete it after confirming', (tester) async {
    await pumpSignedIn(tester);
    await openQuickAdd(tester, 'مصروف');
    await tester.enterText(find.byType(TextField).first, '50');
    await tester.tap(find.text('بقالة'));
    await tester.ensureVisible(find.text('كاش'));
    await tester.tap(find.text('كاش'));
    await tester.enterText(find.byType(TextField).at(1), 'للتعديل');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'حفظ'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);

    await openTransactions(tester);
    await tester.tap(find.text('مصروفات'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TxRow, 'بقالة').first);
    await settle(tester);
    expect(find.text('تفاصيل المصروف'), findsOneWidget);
    await tester.tap(find.text('تعديل'));
    await settle(tester);
    expect(find.text('تعديل المصروف'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '75.5');
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'حفظ التعديلات'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ التعديلات'));
    await settle(tester);
    expect(find.text('تم حفظ التعديلات'), findsOneWidget);

    await tester.tap(find.widgetWithText(TxRow, 'بقالة').first);
    await settle(tester);
    await tester.tap(find.text('حذف').last);
    await tester.pumpAndSettle();
    expect(find.text('حذف المصروف'), findsOneWidget);
    await tester.tap(find.text('حذف').last);
    await settle(tester);
    expect(find.text('تم حذف المصروف'), findsOneWidget);
  });

  testWidgets('leaving a filled form asks first', (tester) async {
    await pumpSignedIn(tester);
    await openQuickAdd(tester, 'دخل');
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.text('تجاهل التغييرات؟'), findsOneWidget);
    await tester.tap(find.text('خروج بدون حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة دخل'), findsNothing);
  });

  testWidgets('a transfer: the destination never offers the source; saved', (tester) async {
    await pumpSignedIn(tester, width: 360);
    await openQuickAdd(tester, 'تحويل');
    expect(find.text('تحويل بين المحافظ'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '200');
    await tester.pumpAndSettle();
    // Neither wallet is chosen for the user; once «كاش» is the source, «إلى محفظة» no longer offers it.
    expect(find.text('الرصيد الحالي: '), findsNothing);
    await tester.tap(find.text('كاش').first);
    await tester.pumpAndSettle();
    expect(find.text('كاش'), findsOneWidget);
    await tester.ensureVisible(find.text('البنك').last);
    await tester.tap(find.text('البنك').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'حفظ'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
    await settle(tester);
    expect(find.text('تم تسجيل التحويل'), findsOneWidget);
  });

  testWidgets('wallets: totals, a wallet\'s statement, a new wallet (EN, light, 320 dp)', (tester) async {
    await pumpSignedIn(tester, width: 320, phone: Brightness.light, english: true);
    await tester.tap(find.text('Wallets'));
    await settle(tester);
    expect(find.byType(WalletCard), findsNWidgets(3));
    await tester.tap(find.byType(WalletCard).first);
    await settle(tester);
    expect(find.textContaining('Current balance'), findsWidgets);
    await tester.binding.handlePopRoute(); // Android back
    await settle(tester);

    await tester.tap(find.byTooltip('Add a wallet'));
    await settle(tester);
    await tester.tap(find.widgetWithText(PrimaryButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.text('This field is required'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Travel');
    await tester.enterText(find.byType(TextField).at(1), '1500');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'Add'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'Add'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('Travel'), 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    expect(find.text('Travel'), findsOneWidget);
    expect(find.byType(WalletCard), findsWidgets);
  });
}
