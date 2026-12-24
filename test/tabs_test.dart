import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/navigation.dart';
import 'package:mally/core/api/api_client.dart' show ApiException;
import 'package:mally/core/i18n/strings.dart';
import 'package:mally/data/smart/smart_repositories.dart' show aiSuggestedPrompts;
import 'package:mally/features/parity/parity_kit.dart' show NavRow;
import 'package:mally/features/smart/ai_screen.dart';
import 'package:mally/features/transactions/transactions_screen.dart';
import 'package:mally/features/wallets/wallets_screen.dart';
import 'package:mally/features/wealth/net_worth_screen.dart';
import 'package:mally/ui/brand/uncle_star.dart';
import 'package:mally/ui/shell/bottom_nav.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:mally/ui/widgets/surfaces.dart' show DirectionalIcon;
import 'package:material_ui/material_ui.dart';

import 'parity_fakes.dart';

/// The bottom bar (home, wallets, «عم فلوس», more), «العمليات» as a page over it, links to a tab from a page over the
/// tabs, and «عم فلوس» as a tab that stays open.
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

  Future<ParityTestRepos> signIn(WidgetTester tester, {double width = 390, double height = 820, bool english = false}) async {
    tester.view.physicalSize = Size(width * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final f = ParityTestRepos();
    await tester.pumpWidget(MallyApp(repositories: f.repos));
    await tester.pumpAndSettle();
    if (english) {
      await tester.ensureVisible(find.text('English'));
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.ensureVisible(find.byType(PrimaryButton));
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    return f;
  }

  Finder inBar(String label) => find.descendant(of: find.byType(MallyBottomNav), matching: find.text(label));

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(inBar(label));
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  Future<void> row(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(find.text(label), 120, scrollable: find.byType(Scrollable).hitTestable().last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await settle(tester);
  }

  /// The assistant's answers: [state] changes as the server's would.
  void assistant(ParityTestRepos f, ({bool pro, bool consented, int asked}) Function() state) {
    f.api.routes['GET /ai/status'] = (_, _) {
      final s = state();
      return {
        ...(parityFixture('ai_status') as Map<String, dynamic>),
        'requiresPro': !s.pro,
        'consented': s.consented,
        'usageToday': {'questions': s.asked, 'tokens': 0},
      };
    };
  }

  const at = '2026-12-24T10:00:00.000Z';
  Map<String, Object?> message(int id, String role, String content, [Map<String, Object?>? meta]) => {'id': id, 'role': role, 'content': content, 'createdAt': at, 'meta': meta};
  Map<String, Object?> conversation(int id, String title) => {'id': id, 'title': title, 'messageCount': 2, 'createdAt': at, 'updatedAt': at};

  testWidgets('the bar: home, wallets, «عم فلوس» with his star, more — in this order, without «العمليات»', (tester) async {
    await signIn(tester);
    final x = [for (final l in ['الرئيسية', 'المحافظ', 'إضافة', 'عم فلوس', 'المزيد']) tester.getCenter(inBar(l)).dx];
    expect(x, [...x]..sort((a, b) => b.compareTo(a)), reason: 'from the right, in Arabic');
    expect(inBar('العمليات'), findsNothing);
    expect(find.descendant(of: find.byType(MallyBottomNav), matching: find.byType(UncleStar)), findsOneWidget);
    await tab(tester, 'المحافظ');
    expect(find.byType(WalletsScreen), findsOneWidget);
    await tab(tester, 'عم فلوس');
    expect(find.byType(AiScreen), findsOneWidget);
    // Back from a tab goes home, as before.
    await back(tester);
    expect(find.text('إجمالي أرصدة المحافظ'), findsOneWidget);
  });

  testWidgets('«العمليات» is the first row of «المزيد»: its own page with the «+», back to where it was opened', (tester) async {
    await signIn(tester);
    await tab(tester, 'المزيد');
    final first = tester.getTopLeft(find.text('العمليات')).dy;
    expect(first, lessThan(tester.getTopLeft(find.text('الالتزامات')).dy));
    await tester.tap(find.text('العمليات'));
    await settle(tester);
    expect(find.byType(TransactionsScreen), findsOneWidget);
    expect(find.byType(MallyBottomNav), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(MallyAddButton));
    await settle(tester);
    expect(find.text('مصروف'), findsWidgets);
    await back(tester); // the «+» sheet
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(TransactionsScreen), findsNothing);
    expect(find.text('ابحث في كل سجلاتك'), findsOneWidget);
  });

  testWidgets('«الكل» beside the latest movements on the dashboard opens «العمليات»; back is the dashboard', (tester) async {
    await signIn(tester);
    await row(tester, 'الكل');
    expect(find.byType(TransactionsScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(TransactionsScreen), findsNothing);
    expect(find.text('أحدث العمليات'), findsOneWidget);
    expect(inBar('الرئيسية'), findsOneWidget);
  });

  testWidgets('a link to a tab works from a page over the tabs: the pages close, then the tab', (tester) async {
    await signIn(tester);
    await tab(tester, 'المزيد');
    await row(tester, 'صافي الثروة');
    expect(find.byType(NetWorthScreen), findsOneWidget);
    BuildContext page() => tester.element(find.byType(NetWorthScreen));
    expect(ShellNavigation.maybeOf(page()), isNull, reason: 'such a page is beside the shell, not inside it');

    await openLink(page(), '/wallets');
    await settle(tester);
    expect(find.byType(NetWorthScreen), findsNothing);
    expect(find.byType(WalletsScreen).hitTestable(), findsOneWidget);

    await tab(tester, 'المزيد');
    await row(tester, 'صافي الثروة');
    await openLink(page(), '/ai-assistant');
    await settle(tester);
    expect(find.byType(NetWorthScreen), findsNothing);
    expect(find.byType(AiScreen).hitTestable(), findsOneWidget);
  });

  testWidgets('a link to «العمليات» opens it once: from it, the way back to it', (tester) async {
    await signIn(tester);
    await tab(tester, 'المزيد');
    await row(tester, 'صافي الثروة');
    await openLink(tester.element(find.byType(NetWorthScreen)), '/expenses');
    await settle(tester);
    expect(find.byType(TransactionsScreen), findsOneWidget);
    // Its bell opens the notifications over it; a notice that points at it goes back to it.
    await openLink(tester.element(find.byType(TransactionsScreen)), '/notifications');
    await settle(tester);
    expect(find.byType(TransactionsScreen, skipOffstage: false), findsOneWidget);
    await openLink(tester.element(find.byType(TransactionsScreen, skipOffstage: false)), '/transactions');
    await settle(tester);
    expect(find.byType(TransactionsScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(TransactionsScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(NetWorthScreen), findsOneWidget, reason: 'opened over it');
  });

  testWidgets('signed out, no page keeps the old account\'s ways', (tester) async {
    final f = await signIn(tester);
    expect(ShellNavigation.overTabs, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(ShellNavigation.overTabs, isNull);
    expect(f.api.writes(), isEmpty);
  });

  testWidgets('a Free account sees what he answers and the way to Pro; the chat opens once Pro starts, without closing the app', (tester) async {
    final f = await signIn(tester);
    var pro = false;
    assistant(f, () => (pro: pro, consented: true, asked: 0));
    f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[];
    // Consented before, so the earlier conversations stay readable; a first-time Free account sees the examples.
    await tab(tester, 'عم فلوس');
    expect(find.byKey(const ValueKey('ai-pro-only')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    pro = true; // from the admin, a payment or an invitation: the app is still open
    await tab(tester, 'الرئيسية');
    await tab(tester, 'عم فلوس');
    expect(find.byKey(const ValueKey('ai-pro-only')), findsNothing);
    expect(find.text('أسئلة اليوم: 0 من 3'), findsOneWidget);
  });

  testWidgets('a first-time Free account: examples to read, nothing to send', (tester) async {
    final f = await signIn(tester);
    assistant(f, () => (pro: false, consented: false, asked: 0));
    await tab(tester, 'عم فلوس');
    expect(find.text('عم فلوس — لمشتركي Pro'), findsOneWidget);
    expect(find.text('تقدر تسأله مثلاً'), findsOneWidget);
    await tester.tap(find.text('فين بصرف أكتر من اللازم؟'));
    await settle(tester);
    expect(f.api.calls.where((c) => c.$1.startsWith('POST /ai/')), isEmpty);
  });

  testWidgets('asking: the day\'s questions count once, before and after the tab is left', (tester) async {
    final f = await signIn(tester);
    var asked = 1;
    assistant(f, () => (pro: true, consented: true, asked: asked));
    f.api.routes['POST /ai/ask'] = (_, body) {
      asked++;
      return {'conversationId': 9, 'question': message(1, 'user', (body as Map)['question'] as String), 'answer': message(2, 'assistant', 'صرفت 230 ج.م على الأكل.')};
    };
    await tab(tester, 'عم فلوس');
    expect(find.text('أسئلة اليوم: 1 من 3'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'صرفت كام على الأكل؟');
    await tester.tap(find.byTooltip('إرسال'));
    await settle(tester);
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsOneWidget);
    expect(find.text('أسئلة اليوم: 2 من 3'), findsOneWidget);
    await tab(tester, 'المحافظ');
    await tab(tester, 'عم فلوس');
    expect(find.text('أسئلة اليوم: 2 من 3'), findsOneWidget, reason: 'read again: not the answer counted twice');
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsOneWidget, reason: 'the conversation is still open');
  });

  for (final (english, server, shown) in [
    (false, 'المساعد مشغول الآن، حاول بعد قليل', 'عم فلوس مشغول الآن، حاول بعد قليل'),
    (true, 'المساعد الذكي غير متاح حالياً، حاول لاحقاً', "Uncle Money isn't available right now, try later"),
  ]) {
    testWidgets('a question that got no answer stays to be sent again; the server\'s message uses his name (${english ? 'English' : 'Arabic'})', (tester) async {
      await tester.runAsync(() => loadServerEnglish(rootBundle)); // as at launch
      final f = await signIn(tester, english: english);
      assistant(f, () => (pro: true, consented: true, asked: 1));
      f.api.routes['POST /ai/ask'] = (_, _) => throw ApiException(status: 503, code: 'AI_UNAVAILABLE', message: server);
      await tab(tester, english ? 'Uncle Money' : 'عم فلوس');
      await tester.enterText(find.byType(TextField), 'صرفت كام؟');
      await tester.tap(find.byTooltip(english ? 'Send' : 'إرسال'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(shown), findsOneWidget);
      await settle(tester);
      expect(find.text('صرفت كام؟'), findsOneWidget);
      expect(find.text(english ? 'Questions today: 1 of 3' : 'أسئلة اليوم: 1 من 3'), findsOneWidget);
    });
  }

  testWidgets('while he answers, the conversation that asked stays: no other one opens in its place', (tester) async {
    final f = await signIn(tester);
    assistant(f, () => (pro: true, consented: true, asked: 0));
    final answer = Completer<Object?>();
    f.api.routes['POST /ai/ask'] = (_, _) => answer.future;
    await tab(tester, 'عم فلوس');
    await tester.enterText(find.byType(TextField), 'صرفت كام؟');
    await tester.tap(find.byTooltip('إرسال'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('جارٍ التفكير…'), findsOneWidget);
    bool open(String tooltip) => tester.widget<IconButton>(find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton))).onPressed != null;
    expect([open('المحادثات'), open('محادثة جديدة'), open('إرسال')], [false, false, false]);
    // Another tab meanwhile: the answer is there on the way back.
    await tester.tap(inBar('الرئيسية'));
    await tester.pump(const Duration(milliseconds: 300));
    answer.complete({'conversationId': 9, 'question': message(1, 'user', 'صرفت كام؟'), 'answer': message(2, 'assistant', 'صرفت 230 ج.م.')});
    await tab(tester, 'عم فلوس');
    expect(find.text('صرفت 230 ج.م.'), findsOneWidget);
    expect([open('المحادثات'), open('محادثة جديدة'), open('إرسال')], [true, true, true]);
  });

  testWidgets('the keyboard rising a little each frame leaves the last message above it', (tester) async {
    final f = await signIn(tester);
    assistant(f, () => (pro: true, consented: true, asked: 0));
    f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[conversation(5, 'مصروف الأكل')];
    f.api.routes['GET /ai/conversations/5'] = (_, _) => {
          ...conversation(5, 'مصروف الأكل'),
          'messages': [for (var i = 1; i <= 24; i++) message(i, i.isOdd ? 'user' : 'assistant', 'رسالة رقم $i')],
        };
    await tab(tester, 'عم فلوس');
    await tester.tap(find.byTooltip('المحادثات'));
    await settle(tester);
    await tester.tap(find.text('مصروف الأكل'));
    await tester.pump();
    expect(find.text('لخّص وضعي المالي هذا الشهر'), findsNothing, reason: 'no empty chat on the way');
    await settle(tester);
    expect(find.text('رسالة رقم 24').hitTestable(), findsOneWidget);
    for (final dp in [40.0, 120.0, 220.0, 300.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: dp * 3);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(find.text('رسالة رقم 24').hitTestable(), findsOneWidget);
    // Reading further up with the keyboard open is left alone.
    await tester.drag(find.text('رسالة رقم 24'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('رسالة رقم 24').hitTestable(), findsNothing);
  });

  testWidgets('Pro ended while the chat was open: the refused question shows the way to the plan', (tester) async {
    final f = await signIn(tester);
    var pro = true;
    assistant(f, () => (pro: pro, consented: true, asked: 0));
    f.api.routes['POST /ai/ask'] = (_, _) => throw const ApiException(status: 402, code: 'PRO_REQUIRED', message: 'المساعد الذكي متاح لمشتركي Pro فقط. اشترك في Pro من صفحة «الاشتراك».');
    await tab(tester, 'عم فلوس');
    pro = false;
    await tester.tap(find.text('هل أنا ماشي على الميزانية؟'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('عم فلوس متاح لمشتركي Pro فقط. اشترك في Pro من صفحة «الاشتراك».'), findsOneWidget);
    await settle(tester);
    expect(find.byKey(const ValueKey('ai-pro-only')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('an earlier conversation opens in the tab; deleting it clears it, deleting another does not', (tester) async {
    final f = await signIn(tester);
    assistant(f, () => (pro: true, consented: true, asked: 0));
    final kept = [conversation(5, 'مصروف الأكل'), conversation(6, 'الميزانية')];
    f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[...kept];
    f.api.routes['GET /ai/conversations/5'] = (_, _) => {...conversation(5, 'مصروف الأكل'), 'messages': [message(1, 'user', 'صرفت كام على الأكل؟'), message(2, 'assistant', 'صرفت 230 ج.م على الأكل.')]};
    for (final id in [5, 6]) {
      f.api.routes['DELETE /ai/conversations/$id'] = (_, _) {
        kept.removeWhere((c) => c['id'] == id);
        return {};
      };
    }
    Future<void> remove(String title) async {
      final line = find.ancestor(of: find.text(title), matching: find.byType(NavRow));
      await tester.tap(find.descendant(of: line, matching: find.byTooltip('حذف')));
      await settle(tester);
    }

    await tab(tester, 'عم فلوس');
    await tester.tap(find.byTooltip('المحادثات'));
    await settle(tester);
    await tester.tap(find.text('مصروف الأكل'));
    await settle(tester);
    expect(find.byType(AiConversationsScreen), findsNothing);
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsOneWidget);

    await tester.tap(find.byTooltip('المحادثات'));
    await settle(tester);
    await remove('الميزانية');
    await back(tester);
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsOneWidget, reason: 'another one was deleted');

    await tester.tap(find.byTooltip('المحادثات'));
    await settle(tester);
    await remove('مصروف الأكل');
    await back(tester);
    expect(find.text('صرفت 230 ج.م على الأكل.'), findsNothing);
    expect(find.text('لخّص وضعي المالي هذا الشهر'), findsOneWidget, reason: 'an empty chat again');
  });

  for (final english in [false, true]) {
    testWidgets('an operation he prepared: the balance before, an arrow, the balance after — the way ${english ? 'English' : 'Arabic'} reads', (tester) async {
      final f = await signIn(tester, english: english);
      assistant(f, () => (pro: true, consented: true, asked: 0));
      f.api.routes['GET /ai/conversations'] = (_, _) => <Object>[conversation(5, 'قهوة')];
      f.api.routes['GET /ai/conversations/5'] = (_, _) => {
            ...conversation(5, 'قهوة'),
            'messages': [
              message(1, 'user', 'سجّل 85 جنيه قهوة من الكاش'),
              message(2, 'assistant', 'راجعها وأكّدها.', {
                'type': 'action',
                'action': {
                  'id': 9,
                  'tool': 'record_expense',
                  'status': 'pending',
                  'preview': {
                    'title': 'تسجيل مصروف',
                    'rows': <Object>[],
                    'impacts': [
                      {'label': 'رصيد كاش', 'before': '1,200.00', 'after': '1,115.00'},
                    ],
                  },
                },
              }),
            ],
          };
      await tab(tester, english ? 'Uncle Money' : 'عم فلوس');
      await tester.tap(find.byTooltip(english ? 'Conversations' : 'المحادثات'));
      await settle(tester);
      await tester.tap(find.text('قهوة'));
      await settle(tester);
      final line = find.ancestor(of: find.text('1,115.00'), matching: find.byType(Row)).first;
      final arrow = find.descendant(of: line, matching: find.byType(DirectionalIcon));
      final x = [tester.getCenter(find.text('1,200.00')).dx, tester.getCenter(arrow).dx, tester.getCenter(find.text('1,115.00')).dx];
      expect(x, [...x]..sort((a, b) => english ? a.compareTo(b) : b.compareTo(a)));
    });
  }

  testWidgets('English at 320 dp: his whole name, and every example in full', (tester) async {
    final f = await signIn(tester, width: 320, height: 640, english: true);
    assistant(f, () => (pro: true, consented: true, asked: 0));
    await tab(tester, 'Uncle Money');
    expect(tester.takeException(), isNull);
    final screen = find.byType(AiScreen);
    // In full: neither cut at its lines, nor given less room than its lines need.
    void whole(String text, {double width = 288}) {
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: find.descendant(of: screen, matching: find.text(text)), matching: find.byType(RichText)));
      expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      expect(paragraph.size.height, greaterThanOrEqualTo(paragraph.getMinIntrinsicHeight(paragraph.size.width) - .01), reason: text);
      expect(paragraph.size.width, lessThanOrEqualTo(width), reason: text);
    }

    String en(String arabic) => tester.element(screen).t(arabic);
    whole('Uncle Money');
    for (final q in aiSuggestedPrompts) {
      await tester.scrollUntilVisible(find.text(en(q)), 60, scrollable: find.descendant(of: screen, matching: find.byType(Scrollable)).first);
      whole(en(q));
    }
  });
}
