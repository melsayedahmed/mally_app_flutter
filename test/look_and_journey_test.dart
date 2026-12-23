import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/core/i18n/strings.dart' show loadServerEnglish;
import 'package:mally/core/money/money.dart';
import 'package:mally/data/cards/cards_repository.dart';
import 'package:mally/data/more/more_repositories.dart' show WalletTrend;
import 'package:mally/features/cards/card_face.dart';
import 'package:mally/features/smart/journey_kit.dart';
import 'package:mally/features/smart/journey_screen.dart';
import 'package:mally/features/utilities/utility_screens.dart' show GuideShot;
import 'package:mally/features/wallets/wallet_card.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'p3_fakes.dart';
import 'parity_fakes.dart';

String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The looks brought over from the web: a credit card's face (colours worked
/// out exactly as the web's cardLook), the wallets' cards with their 30-day
/// trend, «رحلتي المالية» on the home page, and the guide's screenshots.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });
  setUp(() => FileActions.instance = FakeFiles());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, ParityTestRepos f, Widget page, {bool english = false}) async {
    await tester.runAsync(() => loadServerEnglish(rootBundle));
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
    Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: page)))));
    await settle(tester);
  }

  test('a card\'s colours are the web\'s (cardLook): presets, a light and a dark colour of your own', () {
    // Reference values from packages/shared cardLook (npx tsx), 2026-12-06.
    const expected = {
      'violet': (['#7c3aed', '#4f46e5', '#1e293b'], '#ffffff'),
      'gold': (['#9b5e07', '#854d0e', '#422006'], '#ffffff'),
      'solid_navy': (['#1e3a8a'], '#ffffff'),
      '#fde68a': (['#fde68a', '#feefb3'], '#0f172a'),
      '#1e40af': (['#1e40af', '#112360'], '#ffffff'),
      '#22c55e': (['#22c55e', '#6fd996'], '#0f172a'),
    };
    for (final e in expected.entries) {
      final look = CardLook.of(e.key);
      expect([for (final s in look.stops) hex(s)], e.value.$1, reason: e.key);
      expect(hex(look.ink), e.value.$2, reason: e.key);
    }
    expect(CardLook.of(null).preset, 'violet', reason: 'no colour: the default look');
    expect(CardLook.of('not-a-colour').preset, 'violet');
    expect(cardNumberText('4821', 'last_four'), '•••• 4821');
    expect(cardNumberText('4821', 'grouped'), '•••• •••• •••• 4821');
    expect(cardNumberText('4821', 'hidden'), isNull);
  });

  test('the card form sends its look; a default look sends no colour', () {
    final j = const CardDraft(name: 'بطاقة', creditLimit: '50000', repaymentMode: 'statement', look: {'nickname': 'السفر', 'network': 'visa', 'color': 'blue', 'accentColor': '#fbbf24', 'numberDisplay': 'grouped'}).toJson(create: false, keep: {'color': 'violet', 'reminderDays': [3]});
    expect(j['color'], 'blue', reason: 'the form\'s choice over the stored one');
    expect(j['network'], 'visa');
    expect(j['accentColor'], '#fbbf24');
    expect(j['numberDisplay'], 'grouped');
    expect(j['reminderDays'], [3], reason: 'settings the form doesn\'t show stay');
    final d = const CardDraft(name: 'بطاقة', creditLimit: '50000', repaymentMode: 'statement', look: {'color': null}).toJson(create: true);
    expect(d.containsKey('color') && d['color'] == null, isTrue);
  });

  testWidgets('a card face: its colour, network wordmark, nickname and masked number', (tester) async {
    final f = ParityTestRepos();
    await open(tester, f, const CardFace(card: CardFaceData(name: 'CIB Platinum', nickname: 'بطاقة السفر', issuer: 'CIB', network: 'visa', lastFour: '4821', color: 'blue')));
    expect(find.text('CIB Platinum'), findsOneWidget);
    expect(find.text('بطاقة السفر'), findsOneWidget);
    expect(find.text('VISA'), findsOneWidget);
    expect(find.text('•••• 4821'), findsOneWidget);
    final box = tester.widgetList<Container>(find.byType(Container)).map((c) => c.decoration).whereType<BoxDecoration>().firstWhere((d) => d.gradient != null);
    expect((box.gradient! as LinearGradient).colors.first, colorOf('#245fe2'));
  });

  testWidgets('a wallet card: colour stripe, balance, opening balance and a rising 30-day trend (English)', (tester) async {
    final f = ParityTestRepos();
    final w = (await tester.runAsync(() => f.repos.wallets.list()))!.firstWhere((w) => !w.isCreditCard);
    final trend = WalletTrend({
      'walletId': w.id,
      'coverage': 'full',
      'days': 30,
      'direction': 'up',
      'percent': '6.25',
      'points': [for (var i = 0; i < 30; i++) {'date': '2026-11-${(i + 1).toString().padLeft(2, '0')}', 'balance': '${1000 + i * 2}.00'}],
    });
    await open(tester, f, WalletCard(wallet: w, trend: trend, trendsLoading: false, onTap: () {}), english: true);
    expect(find.text(w.name), findsOneWidget);
    expect(find.text('+6.25%'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.textContaining('Opening'), findsOneWidget);
    expect(trendPercentText(WalletTrend(const {'direction': 'down', 'percent': '-0.00'})), '−<0.01%');
    expect(trendPercentText(WalletTrend(const {'direction': 'down', 'percent': '-3.20'})), '−3.20%');
    expect(tester.takeException(), isNull);
  });

  testWidgets('«رحلتي المالية» on the home page: level, progress, streak, league, the week\'s challenge — and it opens the journey', (tester) async {
    final f = ParityTestRepos();
    var opened = '';
    await open(tester, f, JourneyCard(onOpen: (_, {challenges = false}) => opened = challenges ? 'challenges' : 'journey'));
    expect(find.text('رحلتك المالية'), findsOneWidget);
    expect(find.text('المنظّم المالي'), findsOneWidget);
    expect(find.text('الدوري البرونزي'), findsOneWidget);
    expect(find.textContaining('للمستوى 8'), findsOneWidget);
    await tester.tap(find.text('المنظّم المالي'));
    expect(opened, 'journey');
    if (find.text('تحدي الأسبوع').evaluate().isNotEmpty) {
      await tester.tap(find.text('تحدي الأسبوع'));
      expect(opened, 'challenges');
    }
    // The journey page opens on the tab asked for.
    Navigator.of(tester.element(find.byType(Scaffold).last)).push(MaterialPageRoute<void>(builder: (_) => const ProgressScreen(initialTab: 1)));
    await settle(tester);
    expect(find.text('كل التصنيفات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every guide topic has its phone screenshot in Arabic and English (kept here, served by the website, not bundled)', () {
    final guide = jsonDecode(File('assets/guide.json').readAsStringSync()) as Map<String, dynamic>;
    final ids = [for (final t in guide['topics'] as List) (t as Map)['id'] as String];
    expect(ids.length, greaterThanOrEqualTo(70));
    for (final id in ids) {
      for (final lang in ['ar', 'en']) {
        final f = File('assets/guide/$lang/$id.jpg');
        expect(f.existsSync(), isTrue, reason: '$lang/$id');
        expect(f.readAsBytesSync().sublist(0, 2), [0xFF, 0xD8], reason: 'a JPEG');
      }
    }
    // The web's copy is what the app shows (GuideShot.urlFor); the 12 MB are not in every install.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('assets/guide/ar/')));
    expect(pubspec, isNot(contains('assets/guide/en/')));
    expect(GuideShot.urlFor('activity', english: false), 'https://mally-finance.com/guide/shots/ar/mobile/activity.jpg');
    expect(GuideShot.urlFor('activity', english: true), 'https://mally-finance.com/guide/shots/en/mobile/activity.jpg');
    expect(journeyStages.length, 9);
    expect(Money.parse('0').isZero, isTrue);
  });
}
