import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/features/auth/login_screen.dart';
import 'package:mally/features/smart/journey_kit.dart' show StreakPill;
import 'package:mally/features/smart/uncle_money_screen.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/features/utilities/import_screens.dart';
import 'package:mally/features/utilities/utility_screens.dart' show Guide;
import 'package:mally/ui/widgets/choices.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart';
import 'parity_fakes.dart';

/// The modules added for parity with the web app, opened from «المزيد» on the
/// real screens with the server's captured answers: Arabic (RTL) and English
/// (LTR), dark and light, narrow and regular widths; what each form sends.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  late FakeFiles files;
  setUp(() {
    files = FakeFiles();
    FileActions.instance = files;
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
    for (var i = 0; i < 160 && find.text(label).hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).hitTestable().last);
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

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  testWidgets('account & security at 320 dp (dark, RTL): profile, devices, two-step status, a password change sent as the API expects', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos, width: 320);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'الحساب والأمان');
    expect(tester.widget<Directionality>(find.byType(Directionality).last).textDirection, TextDirection.rtl);
    expect(find.text('flutter.dev@mally.test'), findsWidgets);
    expect(find.text('بيانات الحساب'), findsOneWidget);
    expect(find.text('غير مؤكَّد'), findsOneWidget);
    await scrollTo(tester, find.text('الأجهزة المسجّلة'));
    await tester.tap(find.text('الأجهزة المسجّلة'));
    await settle(tester);
    expect(find.text('هذا الجهاز'), findsOneWidget);
    await scrollTo(tester, find.text('لا توجد أجهزة مرتبطة'));
    expect(find.text('لا توجد أجهزة مرتبطة'), findsOneWidget);
    await back(tester);
    await scrollTo(tester, find.text('التحقق بخطوتين'));
    await tester.tap(find.text('التحقق بخطوتين'));
    await settle(tester);
    expect(find.text('غير مفعّل'), findsOneWidget);
    expect(find.text('تفعيل التحقق بخطوتين'), findsOneWidget);
    await back(tester);
    await scrollTo(tester, find.text('تغيير كلمة المرور'));
    await tester.tap(find.text('تغيير كلمة المرور').first);
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'OldPass2026');
    await tester.enterText(fields.at(1), 'NewPass2026x');
    await tester.enterText(fields.at(2), 'Different99');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);
    expect(f.api.writes(), isEmpty, reason: 'nothing is sent while the form is invalid');
    await tester.enterText(fields.at(2), 'NewPass2026x');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final sent = f.api.writes().single;
    expect(sent.$1, 'POST /account/change-password');
    expect(sent.$3, {'currentPassword': 'OldPass2026', 'password': 'NewPass2026x', 'confirmPassword': 'NewPass2026x'});
  });

  testWidgets('عم فلوس: the tone and its example; the switch saves', (tester) async {
    final f = ParityTestRepos();
    var state = <String, Object?>{'enabled': false, 'tone': 'honest', 'delayMinutes': 3, 'dailyCap': 10, 'sentToday': 0};
    f.api.routes['GET /uncle-money'] = (_, _) => state;
    f.api.routes['PUT /uncle-money'] = (_, body) => state = {...state, ...(body as Map<String, Object?>)};
    await openMore(tester, f.repos);
    Navigator.of(tester.element(find.text('المزيد').first)).push(MaterialPageRoute<void>(builder: (_) => const UncleMoneyScreen()));
    await settle(tester);
    expect(find.text('عم فلوس'), findsWidgets);
    expect(find.textContaining('ده مش احتياج، ده سهر'), findsOneWidget);

    await tester.tap(find.text('من غير رحمة'));
    await settle(tester);
    expect(f.api.writes().last.$1, 'PUT /uncle-money');
    expect(f.api.writes().last.$3, {'tone': 'ruthless'});
    expect(find.textContaining('اقفل الموبايل ونام'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await settle(tester);
    expect(f.api.writes().last.$3, {'enabled': true});
    expect(f.api.writes().where((w) => w.$1.contains('/ai/')), isEmpty);
    expect(find.text('اتبعت النهارده: 0'), findsOneWidget);
  });

  testWidgets('More: the account card shows the name and the plan, and opens the profile', (tester) async {
    final f = ParityTestRepos();
    f.api.routes['GET /account'] = (_, _) => {...parityFixture('account') as Map<String, dynamic>, 'displayName': 'سارة'};
    f.api.routes['GET /billing'] = (_, _) => {...parityFixture('billing') as Map<String, dynamic>, 'plan': 'pro', 'onTrial': true};
    await openMore(tester, f.repos);
    expect(find.text('سارة'), findsOneWidget);
    expect(find.text('تجربة Pro'), findsOneWidget);
    await tester.tap(find.text('سارة'));
    await settle(tester);
    expect(find.text('الحساب والأمان'), findsWidgets);
    expect(find.text('بيانات الحساب'), findsOneWidget, reason: 'the profile (الحساب والأمان) is open');
  });

  testWidgets('deleting the account: the password and the typed word first, a last confirmation, then sign-in with a notice', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'الحساب والأمان');
    await scrollTo(tester, find.text('حذف الحساب نهائياً'));
    await tester.tap(find.text('حذف الحساب نهائياً'));
    await settle(tester);
    expect(find.textContaining('ننصحك بتصدير نسخة من بياناتك أولاً'), findsOneWidget);
    expect(tester.widget<PrimaryButton>(find.byType(PrimaryButton).last).danger, isTrue, reason: 'the delete button is red');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'MyPass2026');
    await tester.enterText(fields.at(1), 'حذف');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    expect(find.text('اكتب «حذف حسابي» للتأكيد'), findsWidgets);
    expect(f.api.writes(), isEmpty, reason: 'nothing is sent before the word is typed out');
    await tester.enterText(fields.at(1), 'حذف حسابي');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    // The last confirmation: cancelling sends nothing.
    expect(find.text('هيتحذف حسابك وكل بياناته من الخادم نهائياً. متأكد؟'), findsOneWidget);
    await tester.tap(find.text('حذف نهائي'));
    await settle(tester);
    final sent = f.api.writes().single;
    expect(sent.$1, 'POST /account/delete');
    expect(sent.$3, {'password': 'MyPass2026', 'confirmation': 'حذف حسابي'});
    // Back to sign-in, saying why (this fake sign-in is the demo one, which shows its own notice in that place).
    expect(tester.widget<LoginScreen>(find.byType(LoginScreen)).notice?.message, 'تم حذف حسابك وكل بياناته نهائياً.');
  });

  testWidgets('subscription & plan in English (light, LTR): limits with usage, prices, a request with a method and proof', (tester) async {
    final f = ParityTestRepos();
    f.api.routes['POST /billing/quote'] = (_, _) => {'billingPeriod': 'monthly', 'listPrice': '50.00', 'discount': '0.00', 'feeAmount': '0.00', 'fee': null, 'amount': '50.00', 'couponCode': null};
    files.nextPick = PickedFile(name: 'receipt.jpg', mimeType: 'image/jpeg', bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]));
    await openMore(tester, f.repos, phone: Brightness.light, english: true);
    await entry(tester, 'Settings');
    await entry(tester, 'Subscription & plan');
    expect(tester.widget<Directionality>(find.byType(Directionality).last).textDirection, TextDirection.ltr);
    expect(find.text('Free plan'), findsOneWidget);
    expect(find.text('Limits & usage'), findsOneWidget);
    expect(find.text('4 / 5'), findsOneWidget, reason: '4 of 5 wallets used');
    await scrollTo(tester, find.text('Subscription request'));
    await tester.tap(find.text('Subscription request'));
    await settle(tester);
    expect(find.text('Amount to pay'), findsWidgets);
    await tester.tap(find.text('InstaPay'));
    await settle(tester);
    await scrollTo(tester, find.text('Choose'));
    await tester.tap(find.text('Choose'));
    await settle(tester);
    expect(find.text('receipt.jpg'), findsOneWidget);
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final sent = f.api.writes().firstWhere((c) => c.$1 == 'POST /billing/requests');
    final body = sent.$3 as Map;
    expect(body['billingPeriod'], 'monthly');
    expect(body['method'], 'instapay');
    expect((body['proof'] as Map)['type'], 'image/jpeg');
    expect(base64Decode((body['proof'] as Map)['data'] as String), [0xFF, 0xD8, 0xFF, 0xD9]);
    expect(body['requestId'], isA<String>());
  });

  testWidgets('transfers, help (the guide and how the numbers work), activity log and what\'s new (RTL)', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos);
    // The transfers: «كل التحويلات» on the wallets tab.
    await tester.tap(find.text('المحافظ').last);
    await settle(tester);
    await entry(tester, 'كل التحويلات');
    expect(find.text('عدد التحويلات'), findsOneWidget);
    expect(find.textContaining('كاش'), findsWidgets);
    expect(f.api.calls.any((c) => c.$1 == 'GET /transfers' && c.$2?['month'] == DateTime.now().month), isTrue);
    await back(tester);
    await tester.tap(find.text('المزيد').last);
    await settle(tester);
    // «المساعدة»: the guide first, how the numbers are calculated in the other tab. The guide is a large asset:
    // decoded on a background isolate, which needs real async in tests.
    await tester.runAsync(() => Guide.load());
    for (var i = 0; i < 160 && find.text('المساعدة').hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('المساعدة').hitTestable().last);
    await tester.pump();
    // The loaded guide completes in the real zone: let it deliver, then settle.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    expect(find.text('البداية'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'الميزانية');
    await settle(tester);
    expect(find.textContaining('الميزانية').hitTestable(), findsWidgets);
    await tester.tap(find.text('كيف تُحسب الأرقام').first);
    await settle(tester);
    expect(find.text('المحافظ والأرصدة'), findsOneWidget);
    expect(find.text('شرح لكل صفحة مع خطوات المهام المهمة.'), findsNothing, reason: 'the guide is the tab beside it, not a row');
    await back(tester);
    // «الإعدادات»: the activity log under «بياناتك», what's new under «الحساب».
    await entry(tester, 'الإعدادات');
    await entry(tester, 'سجل النشاط');
    expect(find.text('تسجيل دخول'), findsWidgets);
    await tester.ensureVisible(find.widgetWithText(ChoicePill, 'أمان الحساب'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoicePill, 'أمان الحساب'));
    await settle(tester);
    expect(f.api.calls.any((c) => c.$1 == 'GET /activity' && c.$2?['action'] == 'security'), isTrue);
    await back(tester);
    await entry(tester, 'آخر التحديثات');
    expect(find.text('لا توجد تحديثات منشورة بعد'), findsOneWidget);
  });

  testWidgets('freelance: overview, a project with stages and payments due; a collection without a wallet is sent as not income', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos, width: 360);
    await entry(tester, 'العمل الحر');
    expect(find.text('قيمة التعاقدات'), findsOneWidget);
    expect(find.text('ليست دخلاً'), findsOneWidget);
    await tester.tap(find.text('المشاريع'));
    await settle(tester);
    expect(find.text('هوية بصرية'), findsOneWidget);
    await tester.tap(find.text('هوية بصرية'));
    await settle(tester);
    expect(find.text('تصميم الشعار'), findsOneWidget);
    expect(find.text('الدفعة المقدمة'), findsOneWidget);
    await scrollTo(tester, find.text('تحصيل'));
    await tester.tap(find.text('تحصيل'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '750');
    await tester.tap(find.text('تسجيل التحصيل بدون التأثير على المحفظة'));
    await settle(tester);
    expect(find.text('لا يغيّر أي رصيد ولا يُحسب دخلاً: يُتابع في المشروع فقط.'), findsOneWidget);
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final sent = f.api.writes().firstWhere((c) => c.$1 == 'POST /freelance/projects/${f.projectId}/receipts');
    final body = sent.$3 as Map;
    expect(body['amount'], '750');
    expect(body['method'], 'no_wallet');
    expect(body['walletId'], isNull);
    expect(body['incomeSourceId'], isNull);
    expect(body['requestId'], isA<String>());
  });

  testWidgets('progress, referrals and the AI assistant\'s consent (nothing is asked before you agree)', (tester) async {
    final f = ParityTestRepos();
    var consented = false;
    f.api.routes['GET /ai/status'] = (_, _) => {...(parityFixture('ai_status') as Map<String, dynamic>), 'consented': consented};
    f.api.routes['POST /ai/consent'] = (_, _) {
      consented = true;
      return {};
    };
    f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[];
    await openMore(tester, f.repos);
    f.api.routes['GET /gamification/xp'] = (q, _) => {
          'items': [
            {'id': 1, 'xp': 15, 'label': 'سجّل يومك', 'category': 'challenges', 'day': '2026-12-06'},
          ],
          'nextCursor': null,
          'totalXp': 1615,
        };
    await entry(tester, 'رحلتي المالية');
    // The header: level, title, streak, league, achievements (web ProfileHeader); the journey's stages.
    expect(find.text('المستوى 7'), findsOneWidget);
    expect(find.text('المنظّم المالي'), findsWidgets);
    expect(find.text('السلسلة'), findsOneWidget);
    expect(find.text('الدوري البرونزي'), findsOneWidget);
    expect(find.text('أنت هنا'), findsOneWidget);
    Future<void> tab(String label) async {
      final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
      final pill = find.widgetWithText(ChoicePill, label);
      for (var i = 0; i < 60 && pill.evaluate().isEmpty; i++) {
        await tester.drag(page, const Offset(0, 300));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.ensureVisible(pill.first);
      await tester.pumpAndSettle();
      await tester.tap(pill.first);
      await settle(tester);
    }

    await tab('التحديات');
    await tab('المكتملة');
    expect(find.text('سجّل يومك'), findsOneWidget);
    await tab('الإنجازات');
    expect(find.text('الخطوة الأولى'), findsOneWidget);
    await tab('المتصدرون');
    expect(find.text('كيف تعمل الدوريات'), findsOneWidget);
    await tab('سجل النقاط');
    expect(find.textContaining('1,615', findRichText: true), findsWidgets);
    expect(f.api.calls.where((c) => c.$1 == 'GET /gamification/xp'), isNotEmpty);
    expect(tester.takeException(), isNull);
    await back(tester);
    await entry(tester, 'دعوة الأصدقاء');
    expect(find.text('GZDN49DD'), findsOneWidget);
    await back(tester);
    await tester.tap(find.text('عم فلوس'));
    await settle(tester);
    expect(find.text('عم فلوس محتاج موافقتك علشان يستخدم أرقامك'), findsOneWidget);
    expect(find.text('ما لا يُرسَل أبداً'), findsOneWidget);
    // A free-tier key: the consent says the provider may use what it receives.
    await scrollTo(tester, find.byKey(const ValueKey('ai-free-tier')));
    expect(find.byKey(const ValueKey('ai-free-tier')), findsOneWidget);
    expect(f.api.calls.where((c) => c.$1 == 'POST /ai/ask'), isEmpty);
    await scrollTo(tester, find.text('أوافق وأبدأ'));
    await tester.tap(find.text('أوافق وأبدأ'));
    await settle(tester);
    expect(f.api.calls.where((c) => c.$1 == 'POST /ai/consent'), hasLength(1));
    expect(find.text('لخّص وضعي المالي هذا الشهر'), findsOneWidget);
    expect(f.api.calls.where((c) => c.$1 == 'POST /ai/ask'), isEmpty, reason: 'no question is sent until you send one');
  });

  testWidgets('the assistant is for Pro: a Free account sees what it is and the plan, and agrees to nothing; after Pro, earlier conversations are read only', (tester) async {
    final f = ParityTestRepos();
    var consented = false;
    const conversation = {'id': 5, 'title': 'مصروف الأكل', 'messageCount': 2, 'createdAt': '2026-12-01T10:00:00.000Z', 'updatedAt': '2026-12-01T10:00:00.000Z'};
    f.api.routes['GET /ai/status'] = (_, _) => {...(parityFixture('ai_status') as Map<String, dynamic>), 'requiresPro': true, 'consented': consented};
    f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[conversation];
    f.api.routes['GET /ai/conversations/5'] = (_, _) => {
          ...conversation,
          'messages': [
            {'id': 1, 'role': 'user', 'content': 'صرفت كام على الأكل؟', 'createdAt': '2026-12-01T10:00:00.000Z', 'meta': null},
            {'id': 2, 'role': 'assistant', 'content': 'صرفت 230 ج.م على الأكل.', 'createdAt': '2026-12-01T10:00:01.000Z', 'meta': null},
          ],
        };
    await openMore(tester, f.repos);
    await tester.tap(find.text('عم فلوس'));
    await settle(tester);
    expect(find.byKey(const ValueKey('ai-pro-only')), findsOneWidget);
    expect(find.text('أوافق وأبدأ'), findsNothing);
    expect(find.byTooltip('المحادثات'), findsNothing);
    await tester.tap(find.text('الترقية إلى Pro'));
    await settle(tester);
    // The plan says the same: the assistant's row is Pro only, not «0 / 0».
    expect(find.text('الحدود والاستخدام'), findsOneWidget);
    expect(find.text('لمشتركي Pro'), findsOneWidget);
    consented = true; // Pro ended: what was asked before stays. Coming back from the plan reads it again.
    await back(tester);
    expect(find.text('محادثاتك السابقة محفوظة: يمكنك قراءتها أو حذفها. اشترك في Pro لتسأل من جديد.'), findsOneWidget);
    expect(find.byTooltip('محادثة جديدة'), findsNothing);
    await tester.tap(find.byTooltip('المحادثات'));
    await settle(tester);
    await tester.tap(find.text('مصروف الأكل'));
    await settle(tester);
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(f.api.calls.where((c) => c.$1.startsWith('POST /ai/')), isEmpty);
  });

  testWidgets('the daily expense reminder has its own switch in the notification settings', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'إعدادات الإشعارات');
    final row = find.widgetWithText(ToggleRow, 'تذكير المصروفات اليومي');
    expect(tester.widget<ToggleRow>(row).value, isTrue);
    await tester.tap(row);
    await settle(tester);
    expect(tester.widget<ToggleRow>(row).value, isFalse);
    final saved = await tester.runAsync(() => f.repos.notifications.preferences());
    expect(saved!.values['inAppExpenseReminder'], isFalse);
    expect(saved.values['inAppFinancial'], isTrue);
  });

  testWidgets('«السلسلة»: the streak pill opens it — the run, the goals reached and next, the month’s active days, and sharing', (tester) async {
    final f = ParityTestRepos();
    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    f.api.routes['GET /gamification/streak'] = (q, _) => {
          'current': 8,
          'best': 12,
          'activeToday': false,
          'lastDay': null,
          'nextMilestone': 14,
          'startedOn': null,
          'goals': [
            {'days': 3, 'reached': true, 'xp': null},
            {'days': 7, 'reached': true, 'xp': 50},
            {'days': 14, 'reached': false, 'xp': 100},
            {'days': 30, 'reached': false, 'xp': 300},
            {'days': 60, 'reached': false, 'xp': 600},
            {'days': 100, 'reached': false, 'xp': 1000},
          ],
          'month': q?['month'] ?? month,
          'activeDays': ['$month-01', '$month-02'],
          'totalActiveDays': 40,
          'firstActiveDay': '$month-01',
        };
    await openMore(tester, f.repos);
    await entry(tester, 'رحلتي المالية');
    await tester.tap(find.byType(StreakPill).first);
    await settle(tester);
    expect(find.text('أيام متتالية'), findsOneWidget);
    expect(find.text('سجّل أي عملية مالية النهارده عشان توصل 9.'), findsOneWidget);
    expect(find.text('أهدافك'), findsOneWidget);
    expect(find.text('+100'), findsOneWidget);
    expect(find.text('12'), findsWidgets);
    expect(find.text('40'), findsOneWidget);
    expect(f.api.calls.where((c) => c.$1 == 'GET /gamification/streak'), isNotEmpty);
    expect(f.api.writes(), isEmpty);
    final share = find.text('مشاركة السلسلة');
    await tester.scrollUntilVisible(share, 300, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    Finder day(String d) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$month-$d — نشط');
    expect(day('01'), findsOneWidget);
    expect(day('02'), findsOneWidget);
    expect(day('03'), findsNothing);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(files.actions.last, contains('سلسلتي في مالي: 8 أيام متتالية'));
  });

  testWidgets('life events: the overview and an event\'s figures; a contribution without a transaction sends no wallet', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos);
    await entry(tester, 'المناسبات الكبرى');
    expect(find.text('زواج 2027'), findsOneWidget);
    await tester.tap(find.text('زواج 2027'));
    await settle(tester);
    expect(find.text('التكلفة المتوقعة'), findsWidgets);
    expect(find.text('الشبكة'), findsOneWidget);
    await scrollTo(tester, find.widgetWithText(OutlinedButton, 'ادخار للمناسبة'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'ادخار للمناسبة'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '2500');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final body = f.api.writes().firstWhere((c) => c.$1 == 'POST /life-events/${f.eventId}/entries').$3 as Map;
    expect(body['kind'], 'contribution');
    expect(body['amount'], '2500');
    expect(body['createTransaction'], isFalse);
    expect(body['walletId'], isNull);
  });

  testWidgets('import wizard: a file read by the server, columns matched by their headers, checked, imported', (tester) async {
    final f = ParityTestRepos();
    files.nextPick = PickedFile(name: 'expenses.csv', mimeType: 'text/csv', bytes: Uint8List.fromList(utf8.encode('x')));
    f.api.routes['POST /imports/analyze'] = (_, _) => {
          'file': {'name': 'expenses.csv', 'type': 'csv', 'size': 120, 'hash': 'a' * 64},
          'sheets': [
            {
              'name': 'Sheet1',
              'headerRow': 1,
              'headers': ['التاريخ', 'المبلغ', 'التصنيف', 'المحفظة', 'الوصف'],
              'rows': [
                {'row': 2, 'cells': ['2026-12-06', '12.34', 'أكل', 'كاش', 'غداء']},
              ],
              'suggestedDataset': 'expenses',
              'tooManyRows': false,
            },
          ],
          'previousImports': <Object>[],
        };
    f.api.routes['POST /imports/preview'] = (_, _) => {'dataset': 'expenses', 'total': 1, 'valid': 1, 'warnings': 0, 'errors': 0, 'duplicates': 0, 'toImport': 1, 'rows': <Object>[], 'missing': {'categories': <Object>[], 'incomeSources': <Object>[]}};
    f.api.routes['POST /imports'] = (_, _) => {'batchId': 9, 'status': 'completed', 'total': 1, 'imported': 1, 'skipped': 0, 'failed': 0, 'failures': <Object>[], 'errorMessage': null, 'createdCategories': <Object>[], 'createdIncomeSources': <Object>[]};
    await openMore(tester, f.repos);
    await entry(tester, 'الإعدادات');
    await entry(tester, 'استيراد البيانات');
    await tester.tap(find.text('اختيار ملف'));
    await settle(tester);
    expect(find.text('expenses.csv'), findsOneWidget);
    await scrollTo(tester, find.text('فحص الملف'));
    await tester.tap(find.text('فحص الملف'));
    await settle(tester);
    final preview = f.api.calls.firstWhere((c) => c.$1 == 'POST /imports/preview').$3 as Map;
    expect(preview['dataset'], 'expenses');
    expect((preview['mapping'] as Map)['date'], 0);
    expect((preview['mapping'] as Map)['amount'], 1);
    expect((preview['mapping'] as Map)['category'], 2);
    expect((preview['mapping'] as Map)['wallet'], 3);
    await scrollTo(tester, find.text('استيراد 1 صف'));
    await tester.tap(find.text('استيراد 1 صف'));
    await settle(tester);
    expect(find.text('تم الاستيراد'), findsOneWidget);
    expect(f.api.calls.where((c) => c.$1 == 'POST /imports'), hasLength(1));
  });

  testWidgets('investment intelligence in English: totals, scanner, risk, decisions, reports, rewards, offerings, Strategy Lab, a calendar event sent', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos, english: true, phone: Brightness.light);
    // Inside «الاستثمارات».
    await entry(tester, 'Investments');
    await entry(tester, 'Investment Intelligence');
    expect(find.text("Portfolios' value"), findsWidgets);
    expect(find.text('محفظة ثاندر'), findsOneWidget);
    await tester.tap(find.text('Risks'));
    await settle(tester);
    expect(find.textContaining('Risk score'), findsOneWidget);
    await back(tester);
    await tester.tap(find.text('Decisions'));
    await settle(tester);
    expect(find.text('Your rules'), findsOneWidget);
    await back(tester);
    for (final (label, expected) in [('Stock scanner', 'With signals'), ('Market data', 'EGX 30'), ('Investment reports', 'Net result'), ('Investment rewards', 'Your points'), ('Subscriptions', 'Offerings'), ('Strategy Lab', 'Experiments')]) {
      await scrollTo(tester, find.text(label));
      await tester.tap(find.text(label));
      await settle(tester);
      expect(find.text(expected), findsWidgets, reason: label);
      await back(tester);
    }
    await scrollTo(tester, find.text('Market calendar'));
    await tester.tap(find.text('Market calendar'));
    await settle(tester);
    await tester.tap(find.text('New event').first);
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'COMI AGM');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final body = f.api.writes().firstWhere((c) => c.$1 == 'POST /investments/calendar/events').$3 as Map;
    expect(body['title'], 'COMI AGM');
    expect(body['kind'], 'agm');
  });

  testWidgets('an asset\'s details: area and location saved with everything else kept (the rent source too)', (tester) async {
    final f = ParityTestRepos();
    await openMore(tester, f.repos);
    await entry(tester, 'الأصول والممتلكات');
    await tester.tap(find.text('شقة التجمع').first);
    await settle(tester);
    await scrollTo(tester, find.text('تعديل التفاصيل'));
    await tester.tap(find.text('تعديل التفاصيل'));
    await settle(tester);
    Finder field(String label) => find.descendant(of: find.widgetWithText(MallyTextField, label), matching: find.byType(TextField));
    await scrollTo(tester, field('الموقع أو العنوان'));
    await tester.enterText(field('الموقع أو العنوان').first, 'التجمع الخامس');
    await scrollTo(tester, field('المساحة'));
    await tester.enterText(field('المساحة'), '145.5');
    await tester.tap(find.byType(PrimaryButton).last);
    await settle(tester);
    final (what, body) = f.wealth.writes.last;
    expect(what, 'updateAsset');
    final b = body! as Map;
    expect((b['details'] as Map)['location'], 'التجمع الخامس');
    expect((b['details'] as Map)['area'], '145.5');
    expect(b.containsKey('incomeSourceId'), isTrue);
    expect(b['valueBasis'], isNotNull);
  });

  test('column matching works on Arabic and English headers (the web\'s suggestMapping)', () {
    final datasets = parseImportDatasets(File('assets/import_datasets.json').readAsStringSync());
    final tx = datasets.firstWhere((d) => d.key == 'transactions');
    final m = suggestImportMapping(tx, ['Transaction Date', 'Amount (EGP)', 'Type', 'Category', 'Account', 'Notes']);
    expect(m['date'], 0);
    expect(m['amount'], 1);
    expect(normalizeImportHeader('التاريخ'), normalizeImportHeader('تاريخ'));
    expect(normalizeImportHeader('المبلغ (ج.م)'), 'مبلغ');
  });
}
