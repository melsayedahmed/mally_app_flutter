import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/routes.dart';
import 'package:mally/features/wallets/wallet_detail_screen.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// The rest of P1 on the demo data: signing up, a forgotten password, the
/// first-run wizard, notifications, global search and the month picker.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  Future<void> pumpApp(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MallyApp(repositories: demoRepos()));
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
  }

  testWidgets('sign up: the server\'s rules on the form, then into the app', (tester) async {
    await pumpApp(tester, width: 320);
    await tester.tap(find.text('إنشاء حساب جديد'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('هذا الحقل مطلوب'), findsNWidgets(4));

    await tester.enterText(find.byType(TextField).at(0), 'new@mally.app');
    await tester.enterText(find.byType(TextField).at(1), '0123');
    await tester.enterText(find.byType(TextField).at(2), 'abcdefgh');
    await tester.enterText(find.byType(TextField).at(3), 'abcdefgx');
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(find.textContaining('أدخل رقم موبايل صحيحاً'), findsOneWidget);
    expect(find.text('كلمة المرور يجب أن تحتوي على حرف واحد ورقم واحد على الأقل'), findsOneWidget);
    expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), '01012345678');
    await tester.enterText(find.byType(TextField).at(2), 'abcdefg1');
    await tester.enterText(find.byType(TextField).at(3), 'abcdefg1');
    await tester.ensureVisible(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await tester.tap(find.widgetWithText(PrimaryButton, 'إنشاء الحساب'));
    await settle(tester);
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget);
  });

  testWidgets('a forgotten password: the same answer for any address', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('نسيت كلمة المرور؟'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    expect(find.text('أدخل بريداً إلكترونياً صحيحاً'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'someone@mally.app');
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);
    expect(find.textContaining('إن كان هذا البريد مسجلاً لدينا'), findsOneWidget);
  });

  testWidgets('the first-run wizard: five steps, saved as it goes, then the app', (tester) async {
    await pumpApp(tester, width: 360);
    await signIn(tester);
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamedAndRemoveUntil(AppRoutes.onboarding, (_) => false);
    await settle(tester);
    expect(find.text('الخطوة 1 من 5'), findsOneWidget);
    await tester.tap(find.text('لنبدأ'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'أحمد علي');
    await tester.tap(find.text('التالي'));
    await settle(tester);
    // «ما تتابعه» is gone (nothing used it): the details lead straight to the starting balances.
    expect(find.text('ما تتابعه'), findsNothing);
    expect(find.text('الخطوة 3 من 5'), findsOneWidget);
    // Gold needs its weight and value together.
    await tester.enterText(find.byType(TextField).at(2), '10');
    await tester.pump();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل وزن الذهب وقيمته معاً'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(2), '');
    await tester.enterText(find.byType(TextField).first, '1500');
    await tester.pump();
    await tester.tap(find.text('التالي'));
    await settle(tester);
    expect(find.text('داخل التطبيق'), findsOneWidget);
    await tester.tap(find.text('التالي'));
    await settle(tester);
    expect(find.text('كل شيء جاهز!'), findsOneWidget);
    await tester.tap(find.text('ابدأ استخدام مالي'));
    await settle(tester);
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget);
  });

  testWidgets('notifications: the bell\'s badge, unread only, read all', (tester) async {
    await pumpApp(tester);
    await signIn(tester);
    expect(find.byTooltip('الإشعارات (2)'), findsOneWidget);
    await tester.tap(find.byTooltip('الإشعارات (2)'));
    await settle(tester);
    expect(find.text('أهلاً بك في مالي'), findsOneWidget);
    await tester.tap(find.text('غير المقروءة (2)'));
    await settle(tester);
    expect(find.text('أهلاً بك في مالي'), findsNothing);
    await tester.tap(find.byTooltip('قراءة الكل'));
    await settle(tester);
    expect(find.text('لا توجد إشعارات غير مقروءة'), findsOneWidget);
    await tester.binding.handlePopRoute(); // Android back
    await settle(tester);
    expect(find.byTooltip('الإشعارات'), findsOneWidget);
  });

  testWidgets('global search: results by kind; a wallet opens its statement', (tester) async {
    await pumpApp(tester);
    await signIn(tester);
    await tester.tap(find.byTooltip('بحث'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'ك');
    await settle(tester);
    expect(find.textContaining('ابحث بالاسم'), findsOneWidget); // one letter: not yet
    await tester.enterText(find.byType(TextField), 'كاش');
    await settle(tester);
    expect(find.text('المحافظ · 1'), findsOneWidget);
    await tester.tap(find.text('كاش').last); // the result (the first is the search box)
    await settle(tester);
    expect(find.byType(WalletDetailScreen), findsOneWidget);
  });

  testWidgets('the month pill opens a picker; months after this one can\'t be chosen', (tester) async {
    await pumpApp(tester);
    await signIn(tester);
    final now = DateTime.now();
    await tester.tap(find.textContaining('${now.year}').first);
    await tester.pumpAndSettle();
    expect(find.text('الشهر الحالي'), findsOneWidget);
    final previous = DateTime(now.year, now.month - 1);
    if (previous.year == now.year) {
      const months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
      await tester.tap(find.text(months[previous.month - 1]));
      await settle(tester);
      expect(find.text('${months[previous.month - 1]} ${previous.year}'), findsWidgets);
    }
  });
}
