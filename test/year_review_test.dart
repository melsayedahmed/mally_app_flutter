import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/settings/app_settings.dart';
import 'package:mally/core/theme/app_theme.dart';
import 'package:mally/data/year_review/year_review.dart';
import 'package:mally/features/year_review/home_banner.dart';
import 'package:mally/features/year_review/year_review_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'parity_fakes.dart';

/// The administrator's home banner (above «أحدث العمليات», app only) and «ملخص السنة»'s story.
void main() {
  Widget wrap(Widget child, {AppRepositories? repos}) => SettingsScope(
        settings: AppSettings(),
        child: Repos(
          repositories: repos ?? AppRepositories.demo(),
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child))),
          ),
        ),
      );

  Map<String, Object?> bannerJson({bool ready = false, int transactions = 6}) => {
        'version': '7-1766300000000',
        'banner': {
          'id': 7,
          'title': 'ملخص عام 2026 في مالي',
          'body': 'رحلتك جاهزة',
          'ctaLabel': 'شوف رحلتك',
          'sideLabel': '2026',
          'backgroundColor': '#dcf05a',
          'textColor': '#111111',
          'accentColor': '#6b8a00',
          'action': 'year_review',
          'actionTarget': null,
          'lockedBody': 'فاضل {0} معاملة ونجهزهولك.',
          'lockedCtaLabel': 'أضف معاملة',
        },
        'yearReview': {'year': 2026, 'transactions': transactions, 'required': 30, 'ready': ready},
      };

  test('the banner from the server: colours, the locked words with the records left, nothing when there is none', () async {
    final api = FixtureApi();
    api.routes['GET /app-banner'] = (_, _) => bannerJson();
    final banner = (await YearReviewRepository(api).currentBanner())!;
    expect(banner.background, const Color(0xFFDCF05A));
    expect(banner.locked, isTrue);
    expect(banner.shownBody, 'فاضل 24 معاملة ونجهزهولك.');
    expect(banner.shownCta, 'أضف معاملة');

    api.routes['GET /app-banner'] = (_, _) => bannerJson(ready: true, transactions: 40);
    final open = (await YearReviewRepository(api).currentBanner())!;
    expect((open.locked, open.shownBody, open.shownCta), (false, 'رحلتك جاهزة', 'شوف رحلتك'));

    api.routes['GET /app-banner'] = (_, _) => null;
    expect(await YearReviewRepository(api).currentBanner(), isNull);
  });

  test('the year’s story is read whole from the server', () async {
    final api = FixtureApi();
    api.routes['GET /year-review/2026'] = (_, _) => demoYearReviewJson(2026);
    final y = await YearReviewRepository(api).review(2026);
    expect(y.months, hasLength(12));
    expect(y.categories.first.name, 'أكل');
    expect(y.saved.formatAbs(), '54,579.50');
    expect(y.netWorth!.change.formatAbs(), '56,500.00');
    expect(y.investing!.stockBuys, 9);
  });

  testWidgets('the ticket shows the words, and closing it hides it until the banner changes', (tester) async {
    String? saved;
    BannerDismissals.read = () async => saved;
    BannerDismissals.write = (v) async => saved = v;
    await tester.pumpWidget(wrap(const HomeBanner()));
    await tester.pumpAndSettle();
    expect(find.text('ملخص عام 2026 في مالي'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('شوف رحلتك'), findsOneWidget);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.text('ملخص عام 2026 في مالي'), findsNothing);
    expect(saved, 'demo-1');

    // Opened again later: still closed (same version).
    await tester.pumpWidget(wrap(const HomeBanner(key: ValueKey('again'))));
    await tester.pumpAndSettle();
    expect(find.text('ملخص عام 2026 في مالي'), findsNothing);
  });

  testWidgets('the story: each screen in turn, tapping goes on, the last one shares without amounts', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const YearReviewScreen(year: 2026, repo: YearReviewRepository(null)),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('رحلتك في مالي'), findsOneWidget);

    final seen = <String>[];
    for (final title in ['السنة دي سجّلت', 'دخل وطلع', 'فلوسك راحت فين؟', 'سنتك شهر بشهر', 'اليوم اللي الفلوس طارت فيه', 'شخصيتك المالية في 2026', 'صافي ثروتك', 'فلوسك اشتغلت كمان', 'اتقدمت قد إيه؟', 'عم فلوس بيقولك', 'ملخص 2026']) {
      await tester.tapAt(const Offset(60, 400));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text(title), findsOneWidget, reason: 'after ${seen.join(' → ')}');
      seen.add(title);
    }
    expect(find.text('شارك'), findsOneWidget);
    expect(find.textContaining('المتوازن'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('before it opens: how many records are left', (tester) async {
    final api = FixtureApi();
    api.routes['GET /year-review/2026'] = (_, _) => {...demoYearReviewJson(2026), 'transactions': 6, 'ready': false};
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: YearReviewScreen(year: 2026, repo: YearReviewRepository(api)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('فاضل 24 معاملة ونجهزهولك.'), findsOneWidget);
    expect(find.text('6 / 30'), findsOneWidget);
    expect(find.text('أضف معاملة'), findsOneWidget);
  });
}
